module Admin
  # Suivi de l'activité des tribus, pour aider les modérateurs à nettoyer les maps
  class TribesController < BaseController
    FILTERS = %w[inactive all].freeze

    def index
      authorize Tribe, :index?
      @filter = FILTERS.include?(params[:filter]) ? params[:filter] : "inactive"
      @map = params[:map].presence
      @maps = Tribe.distinct.order(:map_name).pluck(:map_name)

      scope = policy_scope(Tribe).preload(:players)
      scope = scope.inactive_on_cluster if @filter == "inactive"
      scope = scope.where(map_name: @map) if @map
      @tribes = scope.order(Tribe.arel_table[:last_seen_at].asc.nulls_first, :map_name, :name)
    end

    # Retire une tribu du suivi (après nettoyage en jeu). Si un membre se reconnecte
    # sur cette map avec cette tribu, elle sera recréée automatiquement.
    def destroy
      @tribe = Tribe.find(params[:id])
      authorize @tribe
      @tribe.destroy

      label = @tribe.name.presence || @tribe.ark_tribe_id
      message = "Tribu « #{label} » (#{@tribe.formatted_map_name}) retirée du suivi."
      respond_to do |format|
        format.turbo_stream { flash.now[:notice] = message }
        format.html { redirect_to admin_tribes_path, notice: message }
      end
    end
  end
end
