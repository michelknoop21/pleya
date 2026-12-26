package nl.michelknoop.pleya.libass.media

import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.MimeTypes
import androidx.media3.common.TrackGroup
import androidx.media3.common.Tracks
import java.util.concurrent.locks.ReentrantLock
import nl.michelknoop.pleya.libass.AssRender
import nl.michelknoop.pleya.libass.AssTrack
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * The app pushes the chosen subtitle size right after open(), before the extractor has
 * found an ASS track and made a renderer. The size has to reach that later renderer and the
 * one of the next title, but only for text that takes it (mpv's sub-ass-override).
 */
class AssHandlerFontScaleTest {

  /** Handle 0 keeps every native call out; only the font scale is recorded. */
  private class RecordingRender : AssRender(0L, ReentrantLock()) {
    var recorded = 1f

    override fun setFontScale(scale: Float) {
      recorded = scale
    }
  }

  private val renders = mutableListOf<RecordingRender>()
  private var headerCalls = 0
  private val handler = AssHandler().apply {
    renderFactory = { RecordingRender().also { renders.add(it) } }
    trackFactory = { AssTrack(0L, ReentrantLock()) }
    headerCallback = { headerCalls++ }
  }

  private val large = 60f / 38f

  private fun format(id: String, header: String? = null): Format = Format.Builder()
    .setId(id)
    .setSampleMimeType(MimeTypes.TEXT_SSA)
    .setInitializationData(if (header == null) emptyList() else listOf(ByteArray(0), header.toByteArray()))
    .build()

  private fun select(format: Format) {
    val group = Tracks.Group(TrackGroup(format), false, intArrayOf(C.FORMAT_HANDLED), booleanArrayOf(true))
    handler.onTracksChanged(Tracks(listOf(group)))
  }

  @Test
  fun `forced size chosen before the renderer exists reaches it`() {
    handler.setAssOverride("force")
    handler.setFontScale(large)
    handler.createRenderIfNeeded()
    assertEquals(large, renders.single().recorded, 0f)
  }

  @Test
  fun `forced size survives the next title`() {
    handler.setAssOverride("force")
    handler.setFontScale(large)
    handler.createRenderIfNeeded()
    handler.onMediaItemTransition(null, 0)
    handler.createRenderIfNeeded()
    assertEquals(listOf(large, large), renders.map { it.recorded })
  }

  @Test
  fun `own styling keeps its size at the start, after a change and on the next title`() {
    for (value in listOf("no", "yes", "scale")) {
      renders.clear()
      handler.setAssOverride(value)
      handler.setFontScale(large)
      handler.createRenderIfNeeded()
      assertEquals(value, 1f, renders.last().recorded, 0f)
      handler.setFontScale(24f / 38f)
      assertEquals(value, 1f, renders.last().recorded, 0f)
      handler.onMediaItemTransition(null, 0)
      handler.createRenderIfNeeded()
      assertEquals(value, 1f, renders.last().recorded, 0f)
      handler.onMediaItemTransition(null, 0)
    }
  }

  @Test
  fun `switching between converted and own styling moves the running renderer both ways`() {
    handler.setFontScale(large)
    handler.createRenderIfNeeded()
    val render = renders.single()
    assertEquals(1f, render.recorded, 0f)
    handler.setAssOverride("force")
    assertEquals(large, render.recorded, 0f)
    handler.setAssOverride("no")
    assertEquals(1f, render.recorded, 0f)
    handler.setAssOverride("strip")
    assertEquals(large, render.recorded, 0f)
  }

  @Test
  fun `header follows the selected track`() {
    val first = format("1", "PlayResY: 288\n[Events]\nFormat: Text")
    val second = format("2", "PlayResY: 1080\n[Events]\nFormat: Text")
    handler.createTrack(first)
    handler.createTrack(second)
    assertNull(handler.selectedHeader)
    select(first)
    assertEquals("PlayResY: 288\n", handler.selectedHeader)
    select(second)
    assertEquals("PlayResY: 1080\n", handler.selectedHeader)
  }

  @Test
  fun `external file reports its header once it has loaded`() {
    handler.createTrack(format("1", "PlayResY: 288\n[Events]\n"))
    select(format("1"))
    val external = format("external_0")
    select(external)
    assertNull("the previous track's header must not answer for this one", handler.selectedHeader)

    val before = headerCalls
    val track = handler.createTrack(external)
    assertNull(handler.selectedHeader)
    assertEquals(before, headerCalls)
    track.readBuffer("PlayResY: 1080\n[Events]\nDialogue: x".toByteArray())
    assertEquals("PlayResY: 1080\n", handler.selectedHeader)
    assertEquals(before + 1, headerCalls)
  }
}
