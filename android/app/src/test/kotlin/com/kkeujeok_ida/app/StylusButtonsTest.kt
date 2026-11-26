package com.kkeujeok_ida.app

import org.junit.Assert.assertEquals
import org.junit.Test

class StylusButtonsTest {
    @Test
    fun mouseStyleBitsGainStylusBits() {
        assertEquals(0x22, stylusButtonState(0x02)) // secondary
        assertEquals(0x44, stylusButtonState(0x04)) // tertiary
        assertEquals(0x20, stylusButtonState(0x20)) // S Pen: unchanged
        assertEquals(0x01, stylusButtonState(0x01)) // tip only: unchanged
        assertEquals(0, stylusButtonState(0))
    }
}
