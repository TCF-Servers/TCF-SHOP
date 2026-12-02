module Admin
  class MonthlyRewardsController < BaseController
    before_action :set_distribution, only: :retry

    def index
      authorize MonthlyRewardDistribution
      @month = rewarded_month
      @month_label = MonthlyRewardDistributor.month_label(@month)
      @tiers = MonthlyRewardTier.points_by_rank
      @preview = MonthlyRewardDistributor.preview(@month)
      @already_distributed = MonthlyRewardDistributor.distributed?(@month)
      @distributions = policy_scope(MonthlyRewardDistribution)
                       .recent
                       .includes(:distributed_by, monthly_rewards: :player)
    end

    # Mise à jour groupée du barème : params[:tiers] = { "1" => "5000", "2" => "", ... }.
    # Un champ vide supprime le palier.
    def tiers
      authorize MonthlyRewardDistribution
      errors = save_tiers

      if errors.any?
        redirect_to admin_monthly_rewards_path, alert: "Barème non enregistré. #{errors.join(' — ')}"
      else
        redirect_to admin_monthly_rewards_path, notice: "Barème des récompenses enregistré."
      end
    end

    def create
      authorize MonthlyRewardDistribution
      distribution = MonthlyRewardDistributor.distribute!(month: rewarded_month, user: current_user)
      label = MonthlyRewardDistributor.month_label(distribution.month)
      redirect_with_outcome(distribution, "Récompenses de #{label} distribuées")
    rescue MonthlyRewardDistributor::Error => e
      redirect_to admin_monthly_rewards_path, alert: e.message
    end

    def retry
      authorize @distribution
      MonthlyRewardDistributor.retry_failed!(@distribution, current_user)
      label = MonthlyRewardDistributor.month_label(@distribution.month)
      redirect_with_outcome(@distribution, "Nouvel essai pour #{label}")
    end

    private

    # On récompense toujours le mois précédent.
    def rewarded_month
      Time.current.last_month.to_date.beginning_of_month
    end

    # Applique params[:tiers] dans une transaction. Renvoie la liste des erreurs (vide si tout est enregistré).
    def save_tiers
      errors = []
      MonthlyRewardTier.transaction do
        (1..MonthlyRewardTier::MAX_RANK).each do |rank|
          error = save_tier(rank, params.dig(:tiers, rank.to_s).to_s.strip)
          errors << error if error
        end
        raise ActiveRecord::Rollback if errors.any?
      end
      errors
    end

    def save_tier(rank, value)
      tier = MonthlyRewardTier.find_or_initialize_by(rank: rank)
      if value.empty?
        tier.destroy if tier.persisted?
        nil
      elsif !tier.update(points: value)
        "Rang #{rank} : #{tier.errors.full_messages.to_sentence}"
      end
    end

    def set_distribution
      @distribution = MonthlyRewardDistribution.find(params[:id])
    end

    def redirect_with_outcome(distribution, base)
      rewards = distribution.monthly_rewards.reload
      sent = rewards.count(&:sent?)
      failed = rewards.size - sent

      if failed.zero?
        redirect_to admin_monthly_rewards_path, notice: "#{base} : #{sent} joueur(s) crédité(s)."
      else
        redirect_to admin_monthly_rewards_path,
                    alert: "#{base} : #{sent} envoi(s) réussi(s), ⚠️ #{failed} en échec — utilisez « Réessayer »."
      end
    end
  end
end
