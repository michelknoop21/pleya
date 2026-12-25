package nl.michelknoop.pleya.libass.media

import java.util.concurrent.locks.ReentrantLock
import nl.michelknoop.pleya.libass.AssRender
import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * The app pushes the chosen subtitle size right after open(), before the extractor has
 * found an ASS track and made a renderer. The size has to reach that later renderer,
 * and the one of the next title.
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
  private val handler = AssHandler().apply {
    renderFactory = { RecordingRender().also { renders.add(it) } }
  }

  @Test
  fun `size chosen before the renderer exists reaches it`() {
    handler.setFontScale(60f / 38f)
    handler.createRenderIfNeeded()
    assertEquals(60f / 38f, renders.single().recorded, 0f)
  }

  @Test
  fun `size survives the next title`() {
    handler.setFontScale(24f / 38f)
    handler.createRenderIfNeeded()
    handler.onMediaItemTransition(null, 0)
    handler.createRenderIfNeeded()
    assertEquals(listOf(24f / 38f, 24f / 38f), renders.map { it.recorded })
  }

  @Test
  fun `size changed during playback reaches the running renderer`() {
    handler.createRenderIfNeeded()
    assertEquals(1f, renders.single().recorded, 0f)
    handler.setFontScale(48f / 38f)
    assertEquals(48f / 38f, renders.single().recorded, 0f)
  }
}
