# Анонимные прохождения живут 7 дней — потом удаляются без следа.
class PurgeAnonymousDataJob < ApplicationJob
  queue_as :default

  def perform
    AssessmentAttempt.stale_anonymous.in_batches(of: 500) do |batch|
      ids = batch.ids
      AttemptScaleScore.where(assessment_attempt_id: ids).delete_all
      AttemptAnswer.where(assessment_attempt_id: ids).delete_all
      batch.delete_all
    end
    Playthrough.stale_anonymous.in_batches(of: 500) do |batch|
      PlaythroughStep.where(playthrough_id: batch.ids).delete_all
      batch.delete_all
    end
    Session.where(updated_at: ...90.days.ago).delete_all
  end
end
