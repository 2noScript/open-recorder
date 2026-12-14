#import <AVFoundation/AVFoundation.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <dispatch/dispatch.h>
#import <stdlib.h>
#import <stdint.h>
#import <string.h>

// Errors returned across the Rust boundary are allocated with strdup and freed there.
static char *audio_error(NSString *message) {
    return strdup((message ?: @"Unknown system audio error").UTF8String);
}

@interface ORSystemAudioRecorder : NSObject <SCStreamOutput, SCStreamDelegate>
@property (strong) SCStream *stream;
@property (strong) AVAssetWriter *writer;
@property (strong) AVAssetWriterInput *input;
@property (strong) NSError *streamError;
@property (assign) BOOL hasSamples;
@property (assign) BOOL sessionStarted;
@property (assign) BOOL paused;
@property (assign) CMTime pausedAt;
@property (assign) CMTime accumulatedPause;
@property (strong) dispatch_queue_t sampleQueue;
@end

@implementation ORSystemAudioRecorder

- (void)stream:(SCStream *)stream didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer ofType:(SCStreamOutputType)type {
    if (type != SCStreamOutputTypeAudio || !CMSampleBufferDataIsReady(sampleBuffer)) return;
    if (self.paused) return;
    if (self.writer.status != AVAssetWriterStatusWriting) return;
    CMSampleBufferRef adjusted = sampleBuffer;
    if (CMTIME_COMPARE_INLINE(self.accumulatedPause, >, kCMTimeZero)) {
        CMItemCount count = 0;
        if (CMSampleBufferGetSampleTimingInfoArray(sampleBuffer, 0, NULL, &count) != noErr || count <= 0) return;
        CMSampleTimingInfo *timing = calloc((size_t)count, sizeof(CMSampleTimingInfo));
        if (!timing) return;
        OSStatus result = CMSampleBufferGetSampleTimingInfoArray(sampleBuffer, count, timing, &count);
        if (result == noErr) {
            for (CMItemCount i = 0; i < count; i++) {
                timing[i].presentationTimeStamp = CMTimeSubtract(timing[i].presentationTimeStamp, self.accumulatedPause);
                if (CMTIME_IS_VALID(timing[i].decodeTimeStamp)) {
                    timing[i].decodeTimeStamp = CMTimeSubtract(timing[i].decodeTimeStamp, self.accumulatedPause);
                }
            }
            result = CMSampleBufferCreateCopyWithNewTiming(kCFAllocatorDefault, sampleBuffer, count, timing, &adjusted);
        }
        free(timing);
        if (result != noErr || !adjusted) return;
    }
    if (!self.sessionStarted) {
        CMTime time = CMSampleBufferGetPresentationTimeStamp(adjusted);
        if (!CMTIME_IS_VALID(time)) {
            if (adjusted != sampleBuffer) CFRelease(adjusted);
            return;
        }
        [self.writer startSessionAtSourceTime:time];
        self.sessionStarted = YES;
    }
    if (self.input.readyForMoreMediaData && [self.input appendSampleBuffer:adjusted]) {
        self.hasSamples = YES;
    }
    if (adjusted != sampleBuffer) CFRelease(adjusted);
}

- (void)stream:(SCStream *)stream didStopWithError:(NSError *)error {
    self.streamError = error;
}
@end

static ORSystemAudioRecorder *activeRecorder;

char *or_system_audio_start(const char *path, uint32_t displayOrdinal) {
    @autoreleasepool {
        if (@available(macOS 13.0, *)) {
            if (activeRecorder) return audio_error(@"System audio capture is already running");
            if (!path) return audio_error(@"Missing system audio output path");

            __block SCShareableContent *content = nil;
            __block NSError *requestError = nil;
            dispatch_semaphore_t contentReady = dispatch_semaphore_create(0);
            [SCShareableContent getShareableContentWithCompletionHandler:^(SCShareableContent *result, NSError *error) {
                content = result;
                requestError = error;
                dispatch_semaphore_signal(contentReady);
            }];
            if (dispatch_semaphore_wait(contentReady, dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC)) != 0) {
                return audio_error(@"Timed out while requesting Screen Recording permission for system audio");
            }
            if (requestError || content.displays.count == 0) {
                return audio_error(requestError.localizedDescription ?: @"No display is available for system audio capture");
            }
            if (displayOrdinal >= content.displays.count) {
                return audio_error(@"Selected display is unavailable for system audio capture");
            }

            ORSystemAudioRecorder *recorder = [ORSystemAudioRecorder new];
            recorder.sampleQueue = dispatch_queue_create("com.openrecorder.system-audio", DISPATCH_QUEUE_SERIAL);
            recorder.accumulatedPause = kCMTimeZero;
            NSURL *url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:path]];
            NSError *error = nil;
            recorder.writer = [[AVAssetWriter alloc] initWithURL:url fileType:AVFileTypeAppleM4A error:&error];
            if (!recorder.writer) return audio_error(error.localizedDescription);
            NSDictionary *settings = @{
                AVFormatIDKey: @(kAudioFormatMPEG4AAC),
                AVSampleRateKey: @48000,
                AVNumberOfChannelsKey: @2,
                AVEncoderBitRateKey: @128000
            };
            recorder.input = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeAudio outputSettings:settings];
            recorder.input.expectsMediaDataInRealTime = YES;
            [recorder.writer addInput:recorder.input];
            if (![recorder.writer startWriting]) return audio_error(recorder.writer.error.localizedDescription);

            SCContentFilter *filter = [[SCContentFilter alloc] initWithDisplay:content.displays[displayOrdinal] excludingWindows:@[]];
            SCStreamConfiguration *configuration = [SCStreamConfiguration new];
            configuration.width = 16;
            configuration.height = 16;
            configuration.capturesAudio = YES;
            configuration.excludesCurrentProcessAudio = YES;
            configuration.sampleRate = 48000;
            configuration.channelCount = 2;
            recorder.stream = [[SCStream alloc] initWithFilter:filter configuration:configuration delegate:recorder];
            if (![recorder.stream addStreamOutput:recorder type:SCStreamOutputTypeAudio sampleHandlerQueue:recorder.sampleQueue error:&error]) {
                [recorder.writer cancelWriting];
                return audio_error(error.localizedDescription);
            }

            __block NSError *startError = nil;
            dispatch_semaphore_t started = dispatch_semaphore_create(0);
            [recorder.stream startCaptureWithCompletionHandler:^(NSError *error) {
                startError = error;
                dispatch_semaphore_signal(started);
            }];
            if (dispatch_semaphore_wait(started, dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC)) != 0) {
                [recorder.stream stopCaptureWithCompletionHandler:nil];
                [recorder.writer cancelWriting];
                return audio_error(@"Timed out starting system audio capture");
            }
            if (startError) {
                [recorder.writer cancelWriting];
                return audio_error(startError.localizedDescription);
            }
            activeRecorder = recorder;
            return NULL;
        }
        return audio_error(@"System audio capture requires macOS 13 or later");
    }
}

void or_system_audio_pause(void) {
    ORSystemAudioRecorder *recorder = activeRecorder;
    if (!recorder) return;
    dispatch_sync(recorder.sampleQueue, ^{
        if (!recorder.paused) {
            recorder.pausedAt = CMClockGetTime(CMClockGetHostTimeClock());
            recorder.paused = YES;
        }
    });
}

void or_system_audio_resume(void) {
    ORSystemAudioRecorder *recorder = activeRecorder;
    if (!recorder) return;
    dispatch_sync(recorder.sampleQueue, ^{
        if (recorder.paused) {
            CMTime elapsed = CMTimeSubtract(CMClockGetTime(CMClockGetHostTimeClock()), recorder.pausedAt);
            recorder.accumulatedPause = CMTimeAdd(recorder.accumulatedPause, elapsed);
            recorder.paused = NO;
        }
    });
}

char *or_system_audio_stop(void) {
    @autoreleasepool {
        ORSystemAudioRecorder *recorder = activeRecorder;
        activeRecorder = nil;
        if (!recorder) return audio_error(@"System audio capture is not running");

        __block NSError *stopError = nil;
        dispatch_semaphore_t stopped = dispatch_semaphore_create(0);
        [recorder.stream stopCaptureWithCompletionHandler:^(NSError *error) {
            stopError = error;
            dispatch_semaphore_signal(stopped);
        }];
        if (dispatch_semaphore_wait(stopped, dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC)) != 0) {
            [recorder.writer cancelWriting];
            return audio_error(@"Timed out stopping system audio capture");
        }
        dispatch_sync(recorder.sampleQueue, ^{});
        if (stopError || recorder.streamError) {
            [recorder.writer cancelWriting];
            return audio_error((stopError ?: recorder.streamError).localizedDescription);
        }
        if (!recorder.hasSamples) {
            [recorder.writer cancelWriting];
            return audio_error(@"No system audio samples were captured; check Screen Recording permission");
        }
        [recorder.input markAsFinished];
        dispatch_semaphore_t finished = dispatch_semaphore_create(0);
        [recorder.writer finishWritingWithCompletionHandler:^{
            dispatch_semaphore_signal(finished);
        }];
        if (dispatch_semaphore_wait(finished, dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC)) != 0) {
            return audio_error(@"Timed out finalizing system audio");
        }
        if (recorder.writer.status != AVAssetWriterStatusCompleted) {
            return audio_error(recorder.writer.error.localizedDescription);
        }
        return NULL;
    }
}
