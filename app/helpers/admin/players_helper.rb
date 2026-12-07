module Admin
  module PlayersHelper
    SORT_INDICATORS = { "asc" => "▲", "desc" => "▼" }.freeze
    ARIA_SORT = { "asc" => "ascending", "desc" => "descending" }.freeze

    # En-tête de colonne cliquable pour trier l'index des joueurs.
    # Un clic sur la colonne active inverse la direction.
    def sortable_th(label, column)
      current = @sort == column ? @direction : nil

      tag.th(aria: { sort: ARIA_SORT.fetch(current, "none") }) do
        link_to admin_players_path(q: @query.presence, sort: column, direction: next_sort_direction(column, current)),
                class: ["admin-table-sort", { "active" => current }],
                title: "Trier par #{label.downcase}",
                data: { turbo_frame: "_top" } do
          safe_join([label, sort_indicator(current)])
        end
      end
    end

    private

    def sort_indicator(current)
      tag.span(SORT_INDICATORS.fetch(current, "↕"), class: "admin-table-sort-indicator", aria: { hidden: true })
    end

    def next_sort_direction(column, current)
      return Admin::PlayersController::DEFAULT_DIRECTIONS[column] unless current

      current == "asc" ? "desc" : "asc"
    end
  end
end
