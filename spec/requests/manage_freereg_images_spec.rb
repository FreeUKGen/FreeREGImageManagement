RSpec.describe 'Image server pages' do
  let(:key) { { image_server_access: 'test-access-key' } }
  let(:file) { { chapman_code: 'KEN', folder_name: 'reg1', image_file_name: 'notes.txt' } }

  it 'refuses the home page' do
    get '/'
    expect(response.body).to include('You are not permitted')
  end

  describe 'without the key' do
    it 'refuses every page' do
      get '/manage_freereg_images/access', params: { chapman_code: 'all' }
      expect(response).to have_http_status(:forbidden)
      get '/manage_freereg_images/images', params: { county: 'KEN', register: 'reg1' }
      expect(response).to have_http_status(:forbidden)
      get '/manage_freereg_images/download', params: file
      expect(response).to have_http_status(:forbidden)
      get '/manage_freereg_images/view', params: file
      expect(response).to have_http_status(:forbidden)
      get '/manage_freereg_images/remove_image', params: file
      expect(response).to have_http_status(:forbidden)
      expect(ImageStore.root.join('KEN', 'reg1', 'notes.txt')).to exist
    end

    it 'refuses a wrong key' do
      get '/manage_freereg_images/download', params: file.merge(image_server_access: 'wrong')
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'with the key' do
    it 'downloads a file in a register folder' do
      get '/manage_freereg_images/download', params: file.merge(key)
      expect(response).to have_http_status(:ok)
      expect(response.body).to eq('notes')
    end

    it 'does not reach files outside the register folders' do
      get '/manage_freereg_images/download', params: key.merge(chapman_code: 'KEN', folder_name: '..', image_file_name: 'secret.txt')
      expect(response).to have_http_status(:not_found)
      get '/manage_freereg_images/view', params: key.merge(chapman_code: 'KEN', folder_name: 'reg1', image_file_name: '../../secret.txt')
      expect(response).to have_http_status(:not_found)
      get '/manage_freereg_images/images', params: { county: '..', register: '..' }
      expect(response).to have_http_status(:not_found)
    end

    it 'lets the pages that follow work from the session' do
      get '/manage_freereg_images/access', params: key.merge(chapman_code: 'all')
      expect(response.body).to include('KEN')
      get '/manage_freereg_images/register_folders', params: { county: 'KEN' }
      expect(response.body).to include('reg1')
      get '/manage_freereg_images/images', params: { county: 'KEN', register: 'reg1' }
      expect(response.body).to include('page1.jpg')
      get '/manage_freereg_images/close'
      get '/manage_freereg_images/images', params: { county: 'KEN', register: 'reg1' }
      expect(response).to have_http_status(:forbidden)
    end

    it 'creates a register folder and returns to FreeREG' do
      get '/manage_freereg_images/create_folder', params: key.merge(chapman_code: 'KEN', folder_name: 'reg2', register: 'r1'),
                                                  headers: { 'Referer' => 'https://www.freereg.org.uk/registers/r1' }
      expect(ImageStore.root.join('KEN', 'reg2')).to be_directory
      expect(response.location).to start_with('https://www.freereg.org.uk/registers/create_image_server_return?')
      expect(response.location).to include('success=Succeeded')
    end

    it 'returns to the FreeREG test site when FreeREG test sent the request' do
      get '/manage_freereg_images/create_folder', params: key.merge(chapman_code: 'KEN', folder_name: 'reg3', register: 'r1'),
                                                  headers: { 'Referer' => 'https://test3.freereg.org.uk/registers/r1' }
      expect(response.location).to start_with('https://test3.freereg.org.uk/')
    end

    it 'returns to FreeREG Beta when Beta sent the request, never to live' do
      get '/manage_freereg_images/create_folder', params: key.merge(chapman_code: 'KEN', folder_name: 'reg4', register: 'r1'),
                                                  headers: { 'Referer' => 'https://beta.freereg.org.uk/registers/r1' }
      expect(response.location).to start_with('https://beta.freereg.org.uk/registers/create_image_server_return?')
    end

    it 'uses the configured FreeREG site when the request came from elsewhere' do
      get '/manage_freereg_images/create_folder', params: key.merge(chapman_code: 'KEN', folder_name: 'reg5', register: 'r1'),
                                                  headers: { 'Referer' => 'https://evil.example/freereg.org.uk' }
      expect(response.location).to start_with('https://www.freereg.org.uk/registers/create_image_server_return?')
    end

    it 'removes an image and returns to FreeREG' do
      get '/manage_freereg_images/remove_image', params: file.merge(key).merge(image_server_group_id: 'g1')
      expect(ImageStore.root.join('KEN', 'reg1', 'notes.txt')).not_to exist
      expect(response.location).to include('image_server_images/return_from_image_deletion?')
      expect(response.location).to include('message=File+deleted')
    end
  end

  describe 'uploading' do
    let(:start) { key.merge(chapman_code: 'KEN', folder_name: 'reg1', register: 'r1', group_id: 'g1', userid: 'u1') }

    def upload(name, content = 'data')
      path = Rails.root.join('tmp', name)
      File.write(path, content)
      Rack::Test::UploadedFile.new(path, 'application/octet-stream', original_filename: name)
    end

    it 'needs the upload form to be opened from FreeREG first' do
      post '/manage_freereg_images', params: { freereg_images: [upload('a.jpg')] }
      expect(response).to have_http_status(:forbidden)
    end

    it 'stores new files, keeps existing ones and returns to FreeREG' do
      get '/manage_freereg_images/upload_images', params: start, headers: { 'Referer' => 'https://www.freereg.org.uk/x' }
      expect(response.body).to include('Upload Freereg Images Files for KEN')
      post '/manage_freereg_images', params: { freereg_images: [upload('page2.jpg'), upload('notes.txt', 'new')] }
      expect(ImageStore.root.join('KEN', 'reg1', 'page2.jpg')).to exist
      expect(File.read(ImageStore.root.join('KEN', 'reg1', 'notes.txt'))).to eq('notes')
      expect(response.location).to start_with('https://www.freereg.org.uk/image_server_groups/upload_return?')
      expect(response.location).to include('files_uploaded=page2.jpg', 'files_exist=notes.txt')
    end

    it 'refuses a file type that is not allowed' do
      get '/manage_freereg_images/upload_images', params: start
      post '/manage_freereg_images', params: { freereg_images: [upload('evil.html')] }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('invalid file type')
      expect(ImageStore.root.join('KEN', 'reg1', 'evil.html')).not_to exist
    end
  end
end
