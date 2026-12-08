namespace :tribes do
  desc "Reprend l'activité des joueurs et des tribus depuis l'historique Discord des connexions " \
       "(DAYS=60 par défaut, DRY_RUN=1 pour simuler sans rien enregistrer)"
  task backfill_from_discord: :environment do
    $stdout.sync = true # progression visible immédiatement dans les logs (heroku run:detached)
    days = ENV.fetch("DAYS", 60).to_i
    dry_run = ENV["DRY_RUN"].present?

    puts "Reprise de l'historique Discord sur #{days} jours#{' (simulation, rien ne sera enregistré)' if dry_run}..."
    stats = TribeHistoryBackfill.new(since: days.days.ago).call(dry_run: dry_run)

    puts <<~REPORT
      #{dry_run ? 'Simulation terminée' : 'Reprise terminée'} :
        - #{stats.messages} messages lus, #{stats.applied} appliqués (les autres n'auraient rien changé)
        - #{stats.logins} connexions et #{stats.logoffs} déconnexions rejouées (#{stats.ignored} messages sans EOS ID ignorés)
        - #{stats.players_created} joueurs créés, #{stats.unknown_players} déconnexions de joueurs inconnus ignorées
        - #{stats.tribes_created} tribus créées
        - appartenances : #{stats.memberships_before} → #{stats.memberships_after}
    REPORT
  end
end
