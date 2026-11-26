package com.kkeujeok_ida.app

import android.view.MotionEvent

// Flutter passes on only the BUTTON_STYLUS_* bits of a pen; some pens report the
// mouse-style bits instead (spec/decisions/android-pen-button.md).
fun stylusButtonState(state: Int): Int {
    var out = state
    if (state and MotionEvent.BUTTON_SECONDARY != 0) out = out or MotionEvent.BUTTON_STYLUS_PRIMARY
    if (state and MotionEvent.BUTTON_TERTIARY != 0) out = out or MotionEvent.BUTTON_STYLUS_SECONDARY
    return out
}

/** A copy of [e] with the stylus bits added, or null when nothing changes. */
// shortcut: batched history samples are not copied (Flutter's touch processor
// reads the current sample only); add them with addBatch if it starts to.
fun withStylusButtons(e: MotionEvent): MotionEvent? {
    if (e.getToolType(e.actionIndex) != MotionEvent.TOOL_TYPE_STYLUS) return null
    val state = stylusButtonState(e.buttonState)
    if (state == e.buttonState) return null
    val props = Array(e.pointerCount) { i ->
        MotionEvent.PointerProperties().also { e.getPointerProperties(i, it) }
    }
    val coords = Array(e.pointerCount) { i ->
        MotionEvent.PointerCoords().also { e.getPointerCoords(i, it) }
    }
    return MotionEvent.obtain(
        e.downTime, e.eventTime, e.action, e.pointerCount, props, coords, e.metaState,
        state, e.xPrecision, e.yPrecision, e.deviceId, e.edgeFlags, e.source, e.flags,
    )
}
