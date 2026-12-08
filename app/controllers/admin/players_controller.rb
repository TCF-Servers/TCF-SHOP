module Admin
  class PlayersController < BaseController
    before_action :set_player, only: [:edit, :update, :destroy]

    PLAYERS = Player.arel_table
    SESSIONS = GameSession.arel_table

    FIRST_TRIBE_NAME_SQL = <<~SQL.squish.freeze
      SELECT MIN(LOWER(tribes.name)) FROM tribe_memberships
      JOIN tribes ON tribes.id = tribe_memberships.tribe_id
      WHERE tribe_memberships.player_id = players.id
    SQL

    # Tri texte insensible à la casse, valeurs vides toujours à la fin
    TEXT_SORT = ->(column) { ->(dir) { [PLAYERS[column].lower.public_send(dir).nulls_last] } }

    # Colonnes triables : clé d'URL => lambda(direction) qui renvoie les clauses de tri Arel.
    SORTABLE_COLUMNS = {
      "name" => TEXT_SORT.call(:in_game_name),
      "platform" => TEXT_SORT.call(:platform_name),
      # Le joueur peut avoir une tribu par map : tri sur le premier nom alphabétique
      "tribe" => ->(dir) { [Arel.sql("(#{FIRST_TRIBE_NAME_SQL}) #{dir.upcase} NULLS LAST")] },
      "discord" => TEXT_SORT.call(:discord_name),
      # votes_count nul compté comme 0
      "votes" => ->(dir) { [PLAYERS.coalesce(PLAYERS[:votes_count], 0).public_send(dir)] },
      # desc : en ligne, puis vus le plus récemment, puis jamais connectés (pas de session)
      "status" => lambda do |dir|
        nulls = dir == :desc ? :nulls_last : :nulls_first
        [SESSIONS[:online], SESSIONS[:updated_at]].map { |column| column.public_send(dir).public_send(nulls) }
      end
    }.freeze

    # Direction appliquée au premier clic sur une colonne
    DEFAULT_DIRECTIONS = Hash.new("asc").merge("status" => "desc", "votes" => "desc").freeze

    def index
      authorize Player, :index?
      @query = params[:q].to_s.strip
      @sort = params[:sort].to_s if SORTABLE_COLUMNS.key?(params[:sort].to_s)
      @direction = %w[asc desc].include?(params[:direction]) ? params[:direction] : DEFAULT_DIRECTIONS[@sort]

      scope = policy_scope(Player).eager_load(:game_session).preload(:tribes)
      scope = scope.search_by_query(@query) if @query.present?
      @players = apply_sort(scope)
    end

    def edit
      authorize @player
    end

    def update
      authorize @player
      if @player.update(player_params)
        respond_to do |format|
          format.turbo_stream
          format.html { redirect_to admin_players_path, notice: "Joueur mis à jour" }
        end
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      authorize @player
      @player.destroy
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to admin_players_path, notice: "Joueur supprimé" }
      end
    end

    private

    # Tri demandé (remplace le rang pg_search), sinon ordre par défaut :
    # rang de pertinence en recherche, en ligne d'abord puis pseudo sinon.
    def apply_sort(scope)
      return scope.reorder(*SORTABLE_COLUMNS[@sort].call(@direction.to_sym), id: :asc) if @sort
      return scope if @query.present?

      scope.order(SESSIONS[:online].desc.nulls_last, in_game_name: :asc)
    end

    def set_player
      @player = Player.find(params[:id])
    end

    def player_params
      params.require(:player).permit(
        :in_game_name,
        :platform_name,
        :eos_id,
        :discord_name,
        :discord_id,
        :votes_count
      )
    end
  end
end
