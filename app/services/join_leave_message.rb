# Analyse des messages "Player logged in" / "Player logged off" postés dans le
# salon JOINLEAVE_CHANNEL_ID. Utilisé par le bot (temps réel) et par la reprise
# de l'historique Discord (TribeHistoryBackfill).
class JoinLeaveMessage
  FIELDS = {
    platform_name: /\*\*PlatformName:\*\* `(.*?)`/,
    in_game_name: /\*\*IngameName\*\*: `(.*?)`/,
    eos_id: /\*\*EOS:\*\* `(.*?)`/,
    ark_tribe_id: /\*\*TribeId:\*\* `(.*?)`/,
    tribe_name: /\*\*TribeName:\*\* `(.*?)`/,
    discord_name: /\*\*DiscordName:\*\* `(.*?)`/,
    discord_id: /\*\*DiscordId:\*\* `(.*?)`/
  }.freeze

  attr_reader :kind, :map_name, *FIELDS.keys

  # Renvoie nil si le message n'est ni une connexion ni une déconnexion
  def self.parse(content)
    content = content.to_s
    kind = if content.include?("Player logged in") then :login
           elsif content.include?("Player logged off") then :logoff
           end
    kind && new(kind, content)
  end

  def initialize(kind, content)
    @kind = kind
    map = content.match(/\*\*(.*?)_WP:\*\*/).to_a[1]
    @map_name = "#{map}_WP" if map
    FIELDS.each { |field, regex| instance_variable_set(:"@#{field}", content.match(regex).to_a[1]) }
  end

  def login?
    kind == :login
  end

  def logoff?
    kind == :logoff
  end
end
