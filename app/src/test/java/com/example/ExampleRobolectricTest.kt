package com.example

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [36])
class ExampleRobolectricTest {

  @Test
  @Config(qualifiers = "fa-rIR")
  fun `Persian app name`() {
    val context = ApplicationProvider.getApplicationContext<Context>()
    val appName = context.getString(R.string.app_name)
    assertEquals("اذکار نور", appName)
  }

  @Test
  @Config(qualifiers = "en-rUS")
  fun `English app name`() {
    val context = ApplicationProvider.getApplicationContext<Context>()
    assertEquals("Nour Adhkar", context.getString(R.string.app_name))
  }
}
