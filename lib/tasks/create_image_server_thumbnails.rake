desc 'Create the thumbnails for every register folder on the image server'
task create_image_server_thumbnails: :environment do
  log = Rails.root.join('log', 'image_server_thumbnails.log')
  File.open(log, 'w') do |out|
    say = ->(text) { puts text; out.puts text }
    say.call('Started creation of thumbnails')
    ImageStore.counties('all').each do |county|
      registers = ImageStore.register_folders(county) || []
      say.call(registers.empty? ? "No registers for #{county}" : "Processing #{county}")
      registers.each do |register|
        _images, thumbnails = ImageStore.images(county, register)
        say.call("#{thumbnails&.size.to_i} thumbnails for #{county} #{register}")
      end
    end
    say.call('Finished')
  end
end
