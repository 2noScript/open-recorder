use std::ffi::{c_char, c_void, CStr, CString};
use std::path::Path;

use crate::error::{AppError, AppResult};

unsafe extern "C" {
    fn or_system_audio_start(path: *const c_char, display_ordinal: u32) -> *mut c_char;
    fn or_system_audio_stop() -> *mut c_char;
    fn or_system_audio_pause();
    fn or_system_audio_resume();
    fn free(ptr: *mut c_void);
}

fn check_result(error: *mut c_char) -> AppResult<()> {
    if error.is_null() {
        return Ok(());
    }
    let message = unsafe { CStr::from_ptr(error).to_string_lossy().into_owned() };
    unsafe { free(error.cast()) };
    Err(AppError::Audio(message))
}

pub fn start(path: &Path, display_ordinal: u32) -> AppResult<()> {
    let path = CString::new(path.to_string_lossy().as_bytes())
        .map_err(|_| AppError::Audio("Invalid system audio output path".into()))?;
    check_result(unsafe { or_system_audio_start(path.as_ptr(), display_ordinal) })
}

pub fn stop() -> AppResult<()> {
    check_result(unsafe { or_system_audio_stop() })
}

pub fn pause() {
    unsafe { or_system_audio_pause() }
}

pub fn resume() {
    unsafe { or_system_audio_resume() }
}
