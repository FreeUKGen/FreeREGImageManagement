module ApplicationHelper
  def title(title = nil)
    return content_for(:title, title) if title.present?

    content_for?(:title) ? "#{content_for(:title)} | FreeReg Image Server" : 'FreeReg Image Server'
  end

  def notice_block(color = 'blue')
    return if flash[:notice].blank?

    tag.div(id: 'notice', style: "color:#{color}") { tag.br + flash[:notice] + tag.br }
  end

  # A "Finished" link that asks first, without needing a JavaScript library
  def finished_link
    link_to 'Finished', close_freereg_image_path, class: 'btn weight--light btn--small',
                                                  onclick: "return confirm('Are you sure you are finished?');"
  end
end
