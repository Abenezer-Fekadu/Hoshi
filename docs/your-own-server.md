# Your own server

Put your manga and videos in one place, and read and watch them on every device.
You need no program on the server: any place that hands out files will do. A tool
describes your folder in one file, `catalog.json`, and the extension **My server**
reads it.

Only offer what you have the right to share. There is no password: whoever knows
the address can open everything.

## 1. Arrange your files

```
My files/
├── My Manga/
│   ├── cover.jpg              optional; else the first page
│   ├── title.json             optional
│   ├── Chapter 1/
│   │   ├── 001.jpg
│   │   └── 002.jpg
│   └── Chapter 2/
└── My Show/                   videos make it an anime
    ├── cover.jpg
    ├── Episode 1.mp4
    ├── Episode 1.en.srt       subtitles of the same name
    └── Episode 2.mp4
```

- **Pictures:** JPEG, PNG, WebP or GIF. Unpack `.cbz` and `.zip` archives first.
- **Videos:** MP4 with H.264 and AAC plays everywhere. MKV and WebM work on most
  devices. This makes an MP4 that starts at once, without losing quality, from an
  MKV that already has H.264 and AAC in it:

  ```bash
  ffmpeg -i "Episode 1.mkv" -map 0:v:0 -map 0:a -c copy -movflags +faststart "Episode 1.mp4"
  ```

- **Subtitles:** `.srt` or `.vtt`, with the language before the ending.
- **Seasons:** Make each its own title, because AniList counts them so. Season
  folders in one title work too, but such episodes do not count on your list.

`title.json` says more about a title. Leave out what you do not need:

```json
{
  "title": "The Name to Show",
  "description": "What it is about.",
  "author": "Me",
  "genres": ["Drama", "Slice of life"],
  "status": "ongoing"
}
```

`status` is `ongoing`, `completed` or `hiatus`.

## 2. Make the catalog and try it at home

Do this in the folder of this repository, with the path to your files:

```bash
dart run server_kit:catalog "/path/to/My files" --serve
```

It lists what it found, says what it cannot use, and offers the files to your
network until you press Ctrl+C. In Hoshi, install **My server** from Hoshi's own
extensions and enter the address it shows, such as `http://192.168.1.20:8090`,
in the settings of the extension. The phone has to be in the same Wi-Fi. If it
finds nothing, the firewall of the computer may be in the way.

## 3. Put it online

Any static host works if it uses HTTPS and can send part of a file, which players
need to jump. Cloudflare R2 does, holds 10 GB for free and
[does not charge for downloads](https://developers.cloudflare.com/r2/pricing/).

1. Make an account at Cloudflare, open **R2** and create a bucket, such as
   `my-files`.
2. Make it public in its **Settings**:
   - To try it, turn on the **Public Development URL**. It ends in `r2.dev` and is
     [slowed down when it is used a lot](https://developers.cloudflare.com/r2/platform/limits/).
   - For daily use, connect a
     [domain of your own](https://developers.cloudflare.com/r2/buckets/public-buckets/)
     under **Custom Domains**. It has to be in the same Cloudflare account.
3. In R2, create an API token with **Object Read & Write** for this bucket only.
4. Install [rclone](https://rclone.org/install/) and run `rclone config`. Make a
   remote called `r2` of the kind **s3** with the provider **Cloudflare**, the two
   keys of the token, and the endpoint
   `https://<account id>.r2.cloudflarestorage.com`. In the advanced settings, set
   [`no_check_bucket`](https://developers.cloudflare.com/r2/examples/rclone/) to
   true.
5. Upload everything:

   ```bash
   rclone copy "/path/to/My files" r2:my-files --progress
   ```

6. Enter the public address in the settings of **My server**.

Keep the two keys to yourself. They are not for Hoshi, nor for this repository.

## Add something later

Put the files into the folder and run the tool again, without `--serve`. Then
upload again; rclone sends only what is new:

```bash
dart run server_kit:catalog "/path/to/My files"
```

```bash
rclone copy "/path/to/My files" r2:my-files --progress
```

New chapters get the date of that day. Leave names as they are afterwards: Hoshi
knows chapters by them, and a new name looks like another chapter.

`rclone copy` never deletes anything online. What you took out of your folder
disappears from Hoshi, but its files stay until you delete them there.

## With a password

This kit has none. For a private collection of manga, use
[Komga](https://komga.org), for which Hoshi has an extension.

## The format

The tool writes this, and you can also make it yourself. Addresses are relative to
`catalog.json` and written as in a link, such as `%20` for a space.

```json
[
  {
    "id": "my-manga", "type": "manga", "title": "My Manga", "cover": "my-manga/cover.jpg",
    "units": [
      { "id": "my-manga/1", "title": "Chapter 1", "number": 1, "added": "2026-12-31T00:00:00Z",
        "pages": ["my-manga/1/001.jpg", "my-manga/1/002.jpg"] }
    ]
  },
  {
    "id": "my-show", "type": "anime", "title": "My Show",
    "units": [
      { "id": "my-show/1", "title": "Episode 1", "number": 1, "video": "my-show/1.mp4",
        "subtitles": [{ "url": "my-show/1.en.srt", "label": "English", "language": "en" }] }
    ]
  }
]
```
