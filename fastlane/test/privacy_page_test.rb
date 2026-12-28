# Regressie op de privacypagina en het adres waar de app naar linkt.
# Draaien: ruby fastlane/test/privacy_page_test.rb
require "minitest/autorun"

PAGE = File.expand_path("../../website/src/routes/privacy/+page.svelte", __dir__)
ABOUT = File.expand_path("../../lib/screens/settings/about_screen.dart", __dir__)

class PrivacyPageTest < Minitest::Test
  # Een build met TRAKT_CLIENT_ID toont de Trakt-login: de gepubliceerde pagina
  # moet Trakt dan benoemen (docs/release-baseline.md, "Trakt login release conditions").
  def test_page_names_trakt_and_its_sharing
    page = File.read(PAGE)
    assert_includes page, "<h3>Trakt (optional)</h3>"
    assert_includes page, "https://trakt.tv/privacy"
    assert_includes page, "Trakt, if you connect your Trakt account and allow Pleya to send your watching"
  end

  # De app kan een Emby-server toevoegen (DEC-141): de pagina noemt Emby dan als
  # mediaserver, en zegt niet meer dan de app doet (App 35). Emby heeft geen
  # Quick Connect, en de app gebruikt Emby Connect niet.
  def test_page_names_emby_as_the_app_uses_it
    page = File.read(PAGE)
    assert_includes page, "<h3>Emby</h3>"
    assert_includes page, "<li>Emby: server URL, access token, username, and user ID</li>"
    assert_includes page, "You sign in directly on your Emby server with your username and password"
    assert_includes page, "Your own Emby server, when signing in with Emby"
    emby = page[/<h3>Emby<\/h3>.*?<\/div>/m]
    refute_includes emby, "Quick Connect"
    refute_match(/Plex (and|or) Jellyfin\b(?!,)/, page)
    # De pagina belooft dat een wijziging de datum bovenaan bijwerkt.
    assert_includes page, "Last Updated: December 28, 2026"
  end

  # De link in Over (about_screen.dart) en de canonical van de pagina zijn één adres.
  def test_the_about_link_is_the_page_address
    default = File.read(ABOUT)[/'PRIVACY_POLICY_URL',\s*defaultValue: '([^']+)'/, 1]
    assert_equal "https://pleya.app/privacy", default
    assert_includes File.read(PAGE), %(<link rel="canonical" href="#{default}" />)
  end
end
