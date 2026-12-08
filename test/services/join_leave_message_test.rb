require "test_helper"

class JoinLeaveMessageTest < ActiveSupport::TestCase
  LOGIN = <<~MSG.freeze
    **TheIsland_WP:** Player logged in
    **PlatformName:** `Steam`
    **IngameName**: `Wulfens`
    **EOS:** `0002aabbccddeeff00112233445566ff`
    **TribeId:** `1234`
    **TribeName:** `Bidule`
    **DiscordName:** `wulfens`
    **DiscordId:** `123456789`
  MSG

  test "analyse une connexion" do
    message = JoinLeaveMessage.parse(LOGIN)

    assert message.login?
    assert_equal "TheIsland_WP", message.map_name
    assert_equal "Wulfens", message.in_game_name
    assert_equal "0002aabbccddeeff00112233445566ff", message.eos_id
    assert_equal "1234", message.ark_tribe_id
    assert_equal "Bidule", message.tribe_name
    assert_equal "Steam", message.platform_name
    assert_equal "wulfens", message.discord_name
    assert_equal "123456789", message.discord_id
  end

  test "analyse une déconnexion" do
    message = JoinLeaveMessage.parse("**Ragnarok_WP:** Player logged off\n**IngameName**: `Wulfens`\n**EOS:** `abc`")

    assert message.logoff?
    assert_equal "Ragnarok_WP", message.map_name
    assert_equal "abc", message.eos_id
    assert_nil message.ark_tribe_id
  end

  test "ignore les autres messages" do
    assert_nil JoinLeaveMessage.parse("Serveur redémarré")
    assert_nil JoinLeaveMessage.parse(nil)
  end
end
