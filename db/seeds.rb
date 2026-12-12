# Контент платформы хранится в YAML (db/seeds/**) и загружается идемпотентно:
# повторный запуск `bin/rails db:seed` обновляет тексты, не ломая прохождения пользователей.
require "yaml"

SEEDS_DIR = Rails.root.join("db/seeds")

def load_yaml(path) = YAML.load_file(path, permitted_classes: [ Symbol ])

ActiveRecord::Base.transaction do
  # ---------- Справочник когнитивных искажений ----------
  load_yaml(SEEDS_DIR.join("distortions.yml")).each_with_index do |attrs, index|
    CognitiveDistortion.unscoped.find_or_initialize_by(key: attrs["key"])
      .update!(attrs.slice("name", "description", "example", "challenge_question").merge(position: index))
  end

  # ---------- Экстренные линии помощи ----------
  lines = load_yaml(SEEDS_DIR.join("crisis_lines.yml"))
  lines.each_with_index do |attrs, index|
    CrisisLine.find_or_initialize_by(phone: attrs["phone"])
      .update!(attrs.slice("name", "description", "hours", "region", "url")
      .merge(position: index, free_of_charge: attrs.fetch("free_of_charge", true), active: true))
  end
  CrisisLine.where.not(phone: lines.map { |l| l["phone"] }).update_all(active: false)

  # ---------- Методики скрининга ----------
  assessment_files = Dir[SEEDS_DIR.join("assessments/*.yml")].sort
  assessment_files.each do |file|
    data = load_yaml(file)
    assessment = Assessment.find_or_initialize_by(slug: data["slug"])
    assessment.update!(data.slice("title", "short_name", "description", "instructions", "source",
                                  "primary_scale", "estimated_minutes", "position")
                           .merge(score_offset: data.fetch("score_offset", 0),
                                  score_direction: data.fetch("score_direction", "lower_is_better"),
                                  form_url: data["form_url"], published: true))

    subscales = data.fetch("subscales", []).each_with_index.to_h do |attrs, index|
      subscale = assessment.subscales.find_or_initialize_by(key: attrs["key"])
      subscale.update!(title: attrs["title"], description: attrs["description"], position: index)
      [ attrs["key"], subscale ]
    end

    option_sets = data.fetch("option_sets", {})
    data["questions"].each.with_index(1) do |attrs, position|
      question = assessment.questions.find_or_initialize_by(position: position)
      prompt = assessment.form_url.present? ? attrs.fetch("prompt", "Утверждение №#{position} в бланке") : attrs.fetch("prompt")
      question.update!(prompt: prompt,
                       hint: attrs["hint"], alert_threshold: attrs["alert_threshold"],
                       subscale: subscales[attrs["subscale"]])

      options = attrs["options"] ||
        (attrs["option_set"] ? option_sets.fetch(attrs["option_set"]) : data.fetch("default_options"))
      options.each.with_index(1) do |option, option_position|
        # Строка — значение равно индексу (BDI: 0..3); массив — [значение, текст]
        value, label = option.is_a?(Array) ? option : [ option_position - 1, option ]
        question.options.find_or_initialize_by(position: option_position).update!(label: label, value: value)
      end
      question.options.where("position > ?", options.size).destroy_all
    end

    data["bands"].each do |attrs|
      subscale = subscales[attrs["scale"]]
      band = assessment.score_bands.find_or_initialize_by(assessment_subscale_id: subscale&.id, min_score: attrs["min"])
      band.update!(max_score: attrs["max"], severity: attrs["severity"], label: attrs["label"],
                   description: attrs["description"], recommendation: attrs["recommendation"])
    end
  end

  # Методики, убранные из YAML, снимаем с публикации — история прохождений пользователей сохраняется
  current_slugs = assessment_files.map { |file| load_yaml(file)["slug"] }
  Assessment.where.not(slug: current_slugs).update_all(published: false)

  # ---------- Игры-новеллы ----------
  distortions = CognitiveDistortion.unscoped.index_by(&:key)

  Dir[SEEDS_DIR.join("stories/*.yml")].sort.each do |file|
    data = load_yaml(file)
    story = Story.find_or_initialize_by(slug: data["slug"])
    story.update!(data.slice("title", "mode", "condition", "summary", "content_warning", "cover_image",
                             "estimated_minutes", "position")
                      .merge(start_node_key: data["start"], published: true))

    data["stats"].each_with_index do |attrs, index|
      story.stats.find_or_initialize_by(key: attrs["key"]).update!(
        label: attrs["label"], initial_value: attrs.fetch("initial", 5),
        min_value: attrs.fetch("min", 0), max_value: attrs.fetch("max", 10),
        polarity: attrs.fetch("polarity", "higher_is_better"), color: attrs.fetch("color", "lamp"), position: index
      )
    end

    # Сначала создаём все узлы, затем — переходы между ними
    nodes = data["nodes"].to_h do |key, attrs|
      node = story.nodes.find_or_initialize_by(key: key)
      node.update!(speaker: attrs["speaker"], body: attrs["body"].strip, scene_image: attrs["scene"],
                   insight: attrs["insight"], ending_kind: attrs["ending"], ending_title: attrs["ending_title"])
      [ key, node ]
    end

    data["nodes"].each do |key, attrs|
      choices = attrs.fetch("choices", [])
      choices.each_with_index do |choice, index|
        target = nodes.fetch(choice["to"]) { raise "#{file}: узел «#{key}» ссылается на несуществующий «#{choice["to"]}»" }
        distortion = choice["distortion"] && distortions.fetch(choice["distortion"])
        nodes[key].choices.find_or_initialize_by(position: index).update!(
          label: choice["label"], target_node: target, cognitive_distortion: distortion,
          effects: choice.fetch("effects", {}), requirements: choice.fetch("requires", {}),
          quality: choice.fetch("quality", "neutral"), feedback: choice["feedback"]
        )
      end
      nodes[key].choices.where("position >= ?", choices.size).each do |stale|
        stale.destroy unless PlaythroughStep.exists?(story_choice_id: stale.id)
      end
      raise "#{file}: узел «#{key}» не концовка, но у него нет выборов" if choices.empty? && attrs["ending"].blank?
    end
  end
end

puts "Загружено: #{Assessment.count} методик, #{AssessmentQuestion.count} вопросов, " \
     "#{Story.count} историй, #{StoryNode.count} сцен, #{StoryChoice.count} выборов, " \
     "#{CognitiveDistortion.count} искажений, #{CrisisLine.active.count} линий помощи."
