# Дневник. Сервер получает и отдаёт только шифротекст — расшифровка и шифрование происходят в браузере.
class JournalEntriesController < ApplicationController
  include PrivatePages

  before_action :require_diary_key
  before_action :set_entry, only: %i[show edit update destroy]

  def index
    @entries = current_user.journal_entries.recent_first
    @entries = @entries.where(kind: params[:kind]) if JournalEntry.kinds.key?(params[:kind])
  end

  def show
  end

  def new
    kind = JournalEntry.kinds.key?(params[:kind]) ? params[:kind] : "free"
    @entry = current_user.journal_entries.new(kind: kind, entry_on: Time.zone.today)
  end

  def create
    @entry = current_user.journal_entries.new(entry_params)
    if @entry.save
      redirect_to @entry, notice: "Запись зашифрована и сохранена."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @entry.update(entry_params)
      redirect_to @entry, notice: "Изменения зашифрованы и сохранены."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @entry.destroy!
    redirect_to journal_entries_path, notice: "Запись удалена навсегда.", status: :see_other
  end

  private
    def require_diary_key
      redirect_to new_diary_key_path unless current_user.diary_key
    end

    def set_entry
      @entry = current_user.journal_entries.find(params[:id])
    end

    # Открытый текст сюда попасть не может: в форме у текстовых полей нет атрибута name
    def entry_params
      params.expect(journal_entry: %i[kind entry_on mood payload])
    end
end
