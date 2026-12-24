# frozen_string_literal: true

module ParserSamples
  def self.posts(title)
    <<~HAML
      %h2 #{title}
      - @posts.each do |post|
        %article.post
          %h3= post.title
          %p= post.body
          = link_to post.author, post
    HAML
  end

  ASCII = posts('Post').freeze
  JAPANESE = posts('投稿一覧').freeze
end
