# The image files on this server: <image directory>/<chapman code>/<register folder>/<image file>.
#
# Every county, folder and file name that comes from a request is checked with safe_name? and, for things that
# should already exist, must be one of the entries actually in the folder (Pathname#children never lists . or ..).
# So a request can only reach files inside the image directory.
class ImageStore
  UPLOAD_EXTENSIONS = %w[jpg jpeg pdf txt png tif tiff rtf doc docx csv xls xlsx].freeze
  THUMBNAIL_READERS = { 'jpg' => 'JPEG', 'jpeg' => 'JPEG', 'tif' => 'TIFF', 'tiff' => 'TIFF' }.freeze
  THUMBNAIL_EXTENSIONS = THUMBNAIL_READERS.keys.freeze
  # thumbnails are only made for folders with fewer files than this (as before)
  THUMBNAIL_FOLDER_LIMIT = 750
  # FreeREG gets the uploaded file names back in the return address, so keep the names short enough for it
  MAX_UPLOAD_NAME_CHARACTERS = 1800

  class << self
    def root
      dir = Pathname.new(Rails.application.config.imagedirectory.to_s)
      dir.absolute? ? dir : Rails.root.join(dir)
    end

    def thumbnail_root
      Rails.root.join('public', 'images')
    end

    # One folder or file name: not blank, not . or .., no slashes or control characters
    def safe_name?(name)
      name = name.to_s
      name.present? && name.length <= 255 && !%w[. ..].include?(name) && !name.match?(%r{[/\\[:cntrl:]]})
    end

    def valid_chapman_code?(code)
      ChapmanCode.value?(code.to_s)
    end

    # The existing entry called name in dir, or nil
    def entry(dir, name)
      return nil unless dir && safe_name?(name) && dir.directory?

      dir.children.find { |path| path.basename.to_s == name.to_s }
    end

    def county_dir(chapman_code)
      found = entry(root, chapman_code)
      found if found&.directory?
    end

    def register_dir(chapman_code, folder_name)
      found = entry(county_dir(chapman_code), folder_name)
      found if found&.directory?
    end

    def image_file(chapman_code, folder_name, file_name)
      return nil unless valid_chapman_code?(chapman_code)

      found = entry(register_dir(chapman_code, folder_name), file_name)
      found if found&.file?
    end

    # County folders: all of them for 'all', otherwise the one matching the code (any case), as before
    def counties(chapman_code)
      return [] unless root.directory?

      names = root.children.select(&:directory?).map { |path| path.basename.to_s }
      names = names.select { |name| name.casecmp?(chapman_code.to_s) } unless chapman_code.to_s == 'all'
      names.sort_by(&:downcase)
    end

    def register_folders(chapman_code)
      dir = county_dir(chapman_code)
      return nil unless dir

      dir.children.select(&:directory?).map { |path| path.basename.to_s }.sort_by(&:downcase)
    end

    # [file names, { file name => thumbnail address }], or nil if there is no such register folder
    def images(chapman_code, folder_name, make_thumbnails: true)
      dir = register_dir(chapman_code, folder_name)
      return nil unless dir

      names = dir.children.select(&:file?).map { |path| path.basename.to_s }.sort_by(&:downcase)
      thumbnails = {}
      if make_thumbnails && names.length < THUMBNAIL_FOLDER_LIMIT
        names.each do |name|
          thumb = thumbnail_for(dir, chapman_code, folder_name, name)
          thumbnails[name] = thumb if thumb
        end
      end
      [names, thumbnails]
    end

    # [proceed, message]
    def create_folders(chapman_code, folder_name)
      return [false, "Invalid Chapman Code #{chapman_code}"] unless valid_chapman_code?(chapman_code)
      return [false, "Invalid register folder name #{folder_name}"] unless safe_name?(folder_name)

      county = root.join(chapman_code)
      message = "#{chapman_code} existed and used."
      unless county.directory?
        county.mkpath
        message = "Created #{chapman_code}."
      end
      register = county.join(folder_name)
      return [false, "#{message}  Register folder for #{folder_name} in #{chapman_code} already exits."] if register.exist?

      register.mkdir
      [true, "#{message}  Created register folder #{folder_name} for #{chapman_code}."]
    end

    # [deleted, message]
    def delete_image(chapman_code, folder_name, file_name)
      file = image_file(chapman_code, folder_name, file_name)
      return [false, 'No file'] unless file

      file.delete
      [true, 'File deleted']
    end

    # Saves uploaded files into the register folder; files already there are left alone.
    # [proceed, message, uploaded names, names that already existed]
    def store_uploads(chapman_code, folder_name, uploads)
      dir = register_dir(chapman_code, folder_name)
      return [false, "There is no folder #{folder_name} for #{chapman_code} on the image server", [], []] unless valid_chapman_code?(chapman_code) && dir

      uploads = Array(uploads).select { |upload| upload.respond_to?(:original_filename) && upload.respond_to?(:path) }
      return [false, 'Please choose one or more files to upload', [], []] if uploads.empty?

      names = uploads.map { |upload| File.basename(upload.original_filename.to_s) }
      unless names.all? { |name| safe_name?(name) && UPLOAD_EXTENSIONS.include?(extension(name)) }
        return [false, 'One or more of the images being uploaded had an invalid file type', [], []]
      end
      if names.sum(&:length) > MAX_UPLOAD_NAME_CHARACTERS
        return [false, 'There were too many files in combination with their names for the upload to succeed', [], []]
      end

      uploaded = []
      existing = []
      uploads.zip(names).each do |upload, name|
        destination = dir.join(name)
        if destination.exist?
          existing << name
        else
          FileUtils.cp(upload.path, destination)
          File.chmod(0o644, destination)
          uploaded << name
        end
      end
      [true, '', uploaded, existing]
    end

    def extension(name)
      File.extname(name.to_s).delete_prefix('.').downcase
    end

    private

    # Address of the 100x100 jpg thumbnail under public/images, made the first time it is needed; nil if the
    # file is not an image we make thumbnails for, or ImageMagick could not read it
    def thumbnail_for(dir, chapman_code, folder_name, name)
      return nil unless THUMBNAIL_EXTENSIONS.include?(extension(name))

      thumb_dir = thumbnail_root.join(chapman_code, folder_name)
      thumb_name = [name, "#{File.basename(name, '.*')}.jpg"].find { |candidate| thumb_dir.join(candidate).file? }
      unless thumb_name
        thumb_name = "#{File.basename(name, '.*')}.jpg"
        thumb_dir.mkpath
        # Name the reader (JPEG or TIFF) so ImageMagick never guesses the format from the file's contents: a file
        # called .jpg that is really another format is refused instead of being read by another reader
        MiniMagick.convert do |convert|
          convert << "#{THUMBNAIL_READERS.fetch(extension(name))}:#{dir.join(name)}[0]"
          convert.thumbnail '100x100'
          convert << "JPEG:#{thumb_dir.join(thumb_name)}"
        end
      end
      '/images/' + [chapman_code, folder_name, thumb_name].map { |part| ERB::Util.url_encode(part) }.join('/')
    rescue StandardError => e
      Rails.logger.warn("IMAGE_SERVER:THUMBNAIL failed for #{chapman_code}/#{folder_name}/#{name}: #{e.class} #{e.message}")
      nil
    end
  end
end
