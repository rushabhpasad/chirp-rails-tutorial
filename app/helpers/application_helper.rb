module ApplicationHelper
  # Renders the user's avatar variant (or a generated initial-letter placeholder).
  def avatar_tag(user, size: :thumb, css: "h-10 w-10 rounded-full object-cover")
    if user.avatar.attached?
      image_tag user.avatar.variant(size), class: css, alt: "@#{user.username}"
    else
      content_tag :span,
        user.username[0, 1].upcase,
        class: "#{css} inline-flex items-center justify-center bg-gray-200 text-gray-600 font-semibold"
    end
  end

  # Renders a Post body with each #hashtag turned into a link to /tags/:name.
  # Scans the RAW text (not the escaped text) so escape sequences like &#39; don't
  # accidentally look like hashtags. Each non-tag chunk is escaped via h();
  # link_to is already html_safe. safe_join concatenates the mix safely.
  def linkify_hashtags(text)
    return "" if text.blank?

    parts   = []
    cursor  = 0
    raw     = text.to_s

    raw.scan(Post::HASHTAG_REGEX) do |(name)|
      m = Regexp.last_match
      parts << h(raw[cursor...m.begin(0)])
      parts << link_to("##{name}", hashtag_path(name: name.downcase),
                       class: "text-blue-600 hover:underline")
      cursor = m.end(0)
    end
    parts << h(raw[cursor..])

    safe_join(parts)
  end
end
