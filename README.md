# FreeREG Image Management

This application is a skinny rails app designed to work with and for the MyopicVicar Freereg appliaction.

It provides access to the underlying image file system on the image server.

## Requirements

- Ruby 3.3 (see `.ruby-version`), Bundler 4
- ImageMagick (`magick` or `convert`) for thumbnails, kept up to date. The app only asks it to read JPEG and TIFF;
  the server's ImageMagick `policy.xml` can also refuse every other format (for example `<policy domain="coder" rights="none" pattern="*" />` then `rights="read|write"` for `{JPEG,TIFF}`)
- Passenger/Apache, as before; Apache serves `public/` (stylesheets, scripts, thumbnails in `public/images`)

## Settings (kept on the server, not in git)

- `config/mongo_config.yml`, the same file and keys as before, per environment:
  `imagedirectory`, `image_server_access`, `application_website`, `application_test_website`
- `config/secrets.yml` (`production: secret_key_base:`) or the `SECRET_KEY_BASE` environment variable
- `config/errbit.yml` (optional): `api_key`, `host`, and `port`/`secure` if the host has no `https://`

MongoDB, Mongoid and CarrierWave are no longer used, so `mongoid.yml` is not needed.

## Access

FreeREG sends the shared key `image_server_access` with each link. Every page needs that key, or a session started
by a link that had it. Folder and file names must be existing entries inside the image directory, so requests
cannot reach other files.

## Tests

    bundle exec rspec
