# The addresses and parameters FreeREG links to are unchanged from the old app
# (MyopicVicar: Source#url_for_image_server, Register#create_folder_url, ImageServerGroup#create_upload_images_url,
# ImageServerImage.create_url and #url_for_delete_image_from_image_server).
Rails.application.routes.draw do
  scope 'manage_freereg_images', controller: 'manage_freereg_images' do
    get 'access', action: :access, as: :access_freereg_image
    get 'register_folders', action: :register_folders, as: :register_folders_freereg_image
    get 'images', action: :images, as: :images_freereg_image
    get 'view', action: :view, as: :view_freereg_image
    get 'download', action: :download, as: :download_freereg_image
    get 'create_folder', action: :create_folder, as: :create_folder_freereg_image
    get 'upload_images', action: :upload_images, as: :upload_images_freereg_image
    get 'remove_image', action: :remove_image, as: :remove_image_freereg_image
    get 'close', action: :close, as: :close_freereg_image
  end
  # the upload form posts here, as before
  post 'manage_freereg_images', to: 'manage_freereg_images#create', as: :manage_freereg_images

  root to: 'manage_freereg_images#index'
end
