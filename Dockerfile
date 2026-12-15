# Build gst-plugins-spotify (required by Mopidy-Spotify)
FROM rust:1.99-alpine3.24 AS gst-plugins-spotify
RUN apk add --update --no-cache git musl-dev pkgconf glib-dev glib-static gstreamer-dev
# 0.15.4+fixup + gstspotify-auth CLI + additional logging
ARG GST_PLUGINS_RS_VERSION=b2efbd4fdd9502d387c2f8e98ceb49ab34bc8b7a
RUN set -eux; \
	git clone -c 'advice.detachedHead=false' https://gitlab.freedesktop.org/gstreamer/gst-plugins-rs.git; \
	cd gst-plugins-rs; \
	git checkout "$GST_PLUGINS_RS_VERSION"
WORKDIR /gst-plugins-rs
ENV RUSTFLAGS='-C target-feature=-crt-static'
RUN cargo build --package gst-plugin-spotify --release

# Build final mopidy container
# TODO: Upgrade to Mopidy 4 - blocked by Iris not supporting it, see https://github.com/jaedb/Iris/issues/999
FROM python:3.14-alpine3.24
RUN set -eux; \
	BUILD_DEPS='python3-dev gcc musl-dev cairo-dev gobject-introspection-dev'; \
	apk add --update --no-cache $BUILD_DEPS py3-pip py3-gst cairo gobject-introspection gst-plugins-good gst-plugins-bad sox openssl ca-certificates git bash jq; \
	python3 -m pip install --break-system-packages \
		setuptools==80.9.0 \
		Mopidy==4.0.5 \
		Mopidy-Mobile==1.11.0 \
		PyGObject==3.58.1 \
		Mopidy-Pibox==4.0.2 \
		Mopidy-Autoplay==0.2.3 \
		Mopidy-MPD==4.0.1 \
		Mopidy-Local==4.0.1 \
		Mopidy-Podcast==4.0.0 \
		Mopidy-SoundCloud==4.0.0 \
		Mopidy-SomaFM==2.1.0 \
		Mopidy-TuneIn==2.0.0 \
		Mopidy-WebM3U==0.1.3 \
		ytmusicapi==1.12.3 \
		yt-dlp==2026.8.19; \
	apk del --purge $BUILD_DEPS

# Mopidy-Spotify==5.0.1+authpatch
ARG MOPIDY_SPOTIFY_VERSION=994b854b3d261210af2053d4fa586d08eae7a79c
RUN python3 -m pip install git+https://github.com/mopidy/mopidy-spotify.git@$MOPIDY_SPOTIFY_VERSION

# Mopidy-Youtube==3.7
ARG MOPIDY_YOUTUBE_VERSION=f14535e6aeec19d5a581aebe4b8143211b462cc4 # 3.7 + ytmusicapi auth patch
RUN python3 -m pip install git+https://github.com/natumbri/mopidy-youtube.git@$MOPIDY_YOUTUBE_VERSION

# yt-dlp==2023.11.16 + patches
#ARG YTDLP_VERSION=bc4ab17b38f01000d99c5c2bedec89721fee65ec
#RUN python3 -m pip install git+https://github.com/yt-dlp/yt-dlp@$YTDLP_VERSION

# Mopidy-Beets==4.0.1 + none-album patch
ARG MOPIDY_BEETS_VERSION=2b1f23804dc6b03764cffcc7154104d2fb0abbff
RUN python3 -m pip install git+https://github.com/mopidy/mopidy-beets@$MOPIDY_BEETS_VERSION

# Mopidy-Subidy==1.0.0 + coverart support
ARG MOPIDY_SUBIDY_VERSION=fa3b21216d1a3b937e926d289f8f18f8277b6cc7
RUN python3 -m pip install git+https://github.com/mgoltzsche/mopidy-subidy@$MOPIDY_SUBIDY_VERSION

COPY --from=gst-plugins-spotify /gst-plugins-rs/target/release/libgstspotify.so /usr/lib/gstreamer-1.0/
COPY --from=gst-plugins-spotify /gst-plugins-rs/target/release/gstspotify-auth /usr/local/bin/

COPY conf /etc/mopidy/extensions.d
RUN set -ex; \
	mkdir -p /etc/mopidy/podcast /config; \
	adduser -Su 100 -G audio -h /var/lib/mopidy mopidy mopidy; \
	addgroup -g 4242 snapserver; \
	addgroup mopidy snapserver; \
	mkdir -m2755 /snapserver; \
	chown mopidy:snapserver /snapserver; \
	touch /IS_CONTAINER; \
	ln -s /etc/mopidy/mopidy.conf /config/mopidy.conf
COPY mopidy.conf /etc/mopidy/mopidy.conf
COPY default-data/Podcasts.opml /etc/mopidy/podcast/Podcasts.opml
COPY default-data /etc/mopidy/default-data
USER mopidy:audio
ENV MOPIDY_MPD_PASSWORD=generate \
	MOPIDY_IRIS_SNAPCAST_PORT=1780
COPY entrypoint.sh ytmusicapi-login.py /
ENTRYPOINT [ "/entrypoint.sh" ]
HEALTHCHECK --interval=15s --timeout=10s CMD wget -O - http://127.0.0.1:6680/mopidy/
