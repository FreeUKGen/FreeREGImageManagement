# Pages FreeREG opens on the image server: browse county and register folders, view, download, upload and remove
# images, and create register folders.
#
# FreeREG signs each link with the shared key (image_server_access), see SignedLink. Every action needs a signed
# link, or a session started by one (the pages that follow it: counties, registers, images, the upload form).
# Until every FreeREG site signs its links, the key itself is still accepted (allow_unsigned_access).
class ManageFreeregImagesController < ApplicationController
  before_action :require_access_key, only: %i[create_folder remove_image upload_images]
  before_action :require_access_key_or_session, only: %i[access register_folders images view download]
  before_action :require_upload_session, only: :create

  def index
    refuse('You are not permitted to use these resources.')
  end

  # Entry from FreeREG's image server menu: the county folders
  def access
    session[:role] = params[:role] if params[:role].present?
    session[:county_chapman_code] = params[:chapman_code] if params[:chapman_code].present?
    @chapman_code = session[:county_chapman_code]
    @counties = ImageStore.counties(@chapman_code)
  end

  def register_folders
    @county = params[:county].to_s
    @registers = ImageStore.register_folders(@county)
    return refuse("There was a problem with locating the register folders for the county of #{@county}.", :not_found) if @registers.nil?

    session[:register_chapman_code] = @county
  end

  def images
    @county = params[:county].to_s
    @register = params[:register].to_s
    @images, @thumbnails = ImageStore.images(@county, @register)
    return if @images

    refuse("There was a problem with locating the images for the register folder #{@register} for the county of #{@county}.", :not_found)
  end

  def view
    send_image(disposition: 'inline')
  end

  def download
    send_image(disposition: 'attachment')
  end

  # From FreeREG when a register is given an image server folder; returns to FreeREG with the result
  def create_folder
    proceed, message = ImageStore.create_folders(params[:chapman_code].to_s, params[:folder_name].to_s)
    redirect_to freereg_url('registers/create_image_server_return',
                            { register: params[:register], folder_name: params[:folder_name],
                              success: proceed ? 'Succeeded' : 'Failed', message: message }),
                allow_other_host: true
  end

  # From FreeREG when an image is deleted; returns to FreeREG with the result
  def remove_image
    _deleted, message = ImageStore.delete_image(params[:chapman_code].to_s, params[:folder_name].to_s, params[:image_file_name].to_s)
    redirect_to freereg_url('image_server_images/return_from_image_deletion',
                            { image_server_group_id: params[:image_server_group_id],
                              image_file_name: params[:image_file_name], message: message }),
                allow_other_host: true
  end

  # The upload form, opened from an image group in FreeREG
  def upload_images
    @chapman_code = params[:chapman_code].to_s
    @folder_name = params[:folder_name].to_s
    unless ImageStore.register_dir(@chapman_code, @folder_name)
      return refuse("There is no folder #{@folder_name} for #{@chapman_code} on the image server.", :not_found)
    end

    session[:upload] = {
      'chapman_code' => @chapman_code, 'folder_name' => @folder_name, 'register' => params[:register].to_s,
      'group_id' => params[:group_id].to_s, 'userid' => params[:userid].to_s, 'freereg_host' => referer_host
    }
    @place = params[:place]
    @church = params[:church]
    @register_type = params[:register_type]
    @image_server_group_name = params[:image_server_group_name].to_s
  end

  def create
    upload = session[:upload]
    proceed, message, uploaded, existing = ImageStore.store_uploads(upload['chapman_code'], upload['folder_name'], params[:freereg_images])
    unless proceed
      flash.now[:notice] = message
      @chapman_code = upload['chapman_code']
      @folder_name = upload['folder_name']
      return render :upload_images, status: :unprocessable_content
    end

    redirect_to freereg_url('image_server_groups/upload_return',
                            { register: upload['register'], folder_name: upload['folder_name'],
                              image_server_group: upload['group_id'], userid: upload['userid'],
                              files_exist: existing.empty? ? ' ' : existing.join('/ '),
                              files_uploaded: uploaded.empty? ? ' ' : uploaded.join('/ ') },
                            host: upload['freereg_host']),
                allow_other_host: true
  end

  def close
    reset_session
  end

  private

  def send_image(disposition:)
    file = ImageStore.image_file(params[:chapman_code].to_s, params[:folder_name].to_s, params[:image_file_name].to_s)
    return refuse("There was a problem with your request. There is no file #{params[:image_file_name]}", :not_found) unless file

    send_file file, disposition: disposition
  end

  def require_access_key
    return session[:image_access] = true if access_key_valid?

    refuse('You are not permitted to use these resources.', :forbidden)
  end

  def require_access_key_or_session
    return if session[:image_access]

    require_access_key
  end

  def require_upload_session
    return if session[:image_access] && session[:upload].is_a?(Hash)

    refuse('Please start the upload again from FreeREG.', :forbidden)
  end

  def access_key_valid?
    config = Rails.application.config
    return true if SignedLink.valid?(config.image_server_access, action_name, request.query_parameters)
    return false unless config.allow_unsigned_access && plain_key_valid?

    Rails.logger.warn("Unsigned image server link for #{action_name} from #{referer_host.presence || 'no referer'}")
    true
  end

  # The old way: the key itself in the link. Turn off with allow_unsigned_access: false once FreeREG signs links.
  def plain_key_valid?
    expected = Rails.application.config.image_server_access.to_s
    expected.present? && ActiveSupport::SecurityUtils.secure_compare(params[:image_server_access].to_s, expected)
  end

  def refuse(message, status = :ok)
    flash.now[:notice] = message
    render :error_message, status: status
  end

  def referer_host
    URI(request.referer.to_s).host.to_s
  rescue URI::InvalidURIError
    ''
  end

  # FreeREG's address for a return page: the FreeREG site the request came from (live, Beta or test), so a tester
  # on Beta is never sent to live. Only freereg.org.uk addresses are trusted; anything else uses the configured site.
  def freereg_url(path, query, host: referer_host)
    "#{freereg_base(host)}#{path}?#{query.to_query}"
  end

  def freereg_base(host)
    host = host.to_s.downcase
    return "https://#{host}/" if host == 'freereg.org.uk' || host.end_with?('.freereg.org.uk')

    config = Rails.application.config
    host.include?('test3') ? config.application_test_website : config.application_website
  end
end
