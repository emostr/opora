# Ход игрока: обновляем скрытые шкалы и мгновенно перерисовываем экран игры через Turbo Stream.
class ChoicesController < ApplicationController
  allow_unauthenticated_access

  def create
    @playthrough = Playthrough.owned_by(current_user, visitor_token).includes(story: :stats).find(params[:playthrough_id])
    choice = @playthrough.current_node.choices.find { |c| c.id == params[:choice_id].to_i }

    # Двойной тап по уже сделанному выбору — не ошибка, просто показываем текущую сцену
    if choice && choice.available_for?(@playthrough.stats) && @playthrough.playing?
      @playthrough.choose!(choice)
      @last_choice = choice
    end

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to playthrough_path(@playthrough), status: :see_other }
    end
  end
end
