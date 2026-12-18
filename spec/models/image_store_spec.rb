RSpec.describe ImageStore do
  describe '.safe_name?' do
    it 'accepts ordinary names' do
      expect(%w[KEN reg1 page1.jpg page\ 2.JPG]).to all(satisfy { |name| described_class.safe_name?(name) })
    end

    it 'refuses blanks, . and .., slashes and control characters' do
      ['', '.', '..', '../KEN', 'a/b', 'a\\b', "a\nb", "a\u0000b"].each do |name|
        expect(described_class.safe_name?(name)).to be(false), name.inspect
      end
    end
  end

  it 'finds only files inside a register folder' do
    expect(described_class.image_file('KEN', 'reg1', 'page1.jpg')).to be_present
    expect(described_class.image_file('KEN', '..', 'secret.txt')).to be_nil
    expect(described_class.image_file('KEN', 'reg1', '../../secret.txt')).to be_nil
    expect(described_class.image_file('XXX', 'reg1', 'page1.jpg')).to be_nil
  end

  it 'lists counties, registers and images' do
    expect(described_class.counties('all')).to eq(['KEN'])
    expect(described_class.counties('ken')).to eq(['KEN'])
    expect(described_class.register_folders('KEN')).to eq(['reg1'])
    images, _thumbnails = described_class.images('KEN', 'reg1', make_thumbnails: false)
    expect(images).to eq(%w[notes.txt page1.jpg])
    expect(described_class.images('KEN', '..')).to be_nil
  end

  it 'creates county and register folders, refusing bad names and existing folders' do
    expect(described_class.create_folders('SRY', 'newreg').first).to be(true)
    expect(described_class.root.join('SRY', 'newreg')).to be_directory
    expect(described_class.create_folders('SRY', 'newreg').first).to be(false)
    expect(described_class.create_folders('SRY', '../escape').first).to be(false)
    expect(described_class.create_folders('NOPE', 'reg').first).to be(false)
  end

  it 'deletes only files inside a register folder' do
    expect(described_class.delete_image('KEN', '..', 'secret.txt')).to eq([false, 'No file'])
    expect(described_class.root.join('secret.txt')).to exist
    expect(described_class.delete_image('KEN', 'reg1', 'notes.txt')).to eq([true, 'File deleted'])
  end
end
