# Affichage des noms de map (colonne map_name, ex. "TheIsland_WP"), partagé par GameSession et Tribe
module MapNaming
  extend ActiveSupport::Concern

  # Nom de map formaté (sans _WP)
  def formatted_map_name
    return nil unless map_name

    map_name.gsub("_WP", "").gsub("The", "The ").gsub("ScorchedEarth", "Scorched Earth").gsub("LostColony",
                                                                                              "Lost Colony")
  end

  # Classe CSS pour la couleur de la map
  def map_css_class
    return "island" unless map_name

    case map_name.downcase
    when /island/ then "island"
    when /scorched/ then "scorched"
    when /aberration/ then "aberration"
    when /extinction/ then "extinction"
    when /genesis/ then "genesis"
    when /ragnarok/ then "ragnarok"
    when /valguero/ then "valguero"
    when /center/ then "center"
    when /lost/ then "lost-colony"
    when /astraeos/ then "astraeos"
    else "island"
    end
  end
end
