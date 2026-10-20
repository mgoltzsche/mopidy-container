##@ Interactive Testing

.PHONY: run-mopidy
run-mopidy: SKAFFOLD_OPTS=-t dev
run-mopidy: image ## Run mopidy container simply using docker.
	mkdir -p data
	docker run --rm --network=host -u `id -u`:`id -g` \
		-e MOPIDY_NO_CHMOD=true \
		-v "`pwd`/data:/var/lib/mopidy" \
		-v /run:/host/run \
		-e PULSE_SERVER=unix:/host/run/user/`id -u`/pulse/native \
		--mount "type=bind,src=$$HOME/.config/pulse,dst=/var/lib/mopidy/.config/pulse" \
                -e HOME=/var/lib/mopidy \
		-e MOPIDY_BEETS_ENABLED=false \
		-e MOPIDY_SUBIDY_ENABLED=false \
		-e MOPIDY_SUBIDY_URL=http://localhost:8337/subsonic \
		-e MOPIDY_WEBM3U_ENABLED=false \
		-e MOPIDY_WEBM3U_SEED_M3U='http://localhost:8337/m3u/playlists/index.m3u?uri-format=subidy:song:3$$id' \
		-e MOPIDY_SPOTIFY_ENABLED=false \
		-e MOPIDY_SPOTIFY_CLIENT_ID=$$MOPIDY_SPOTIFY_CLIENT_ID \
		-e MOPIDY_SPOTIFY_CLIENT_SECRET=$$MOPIDY_SPOTIFY_CLIENT_SECRET \
		-e MOPIDY_DEBUG=3 \
		-e MOPIDY_OPTS=-v \
		ghcr.io/mgoltzsche/mopidy:dev

.PHONY: run-snapcast-compose
run-snapcast-compose: ## Run compose project with snapcast.
	make SKAFFOLD_OPTS='-t dev'
	docker compose up

.PHONY: clean-data
clean-data: ## Delete temporary mopidy data.
	docker run --rm -v "`pwd`:/src" -w /src alpine:3.24 rm -rf data

##@ 3rd Party Service Authentication

.PHONY: spotify-auth
spotify-auth: SKAFFOLD_OPTS=-t dev
spotify-auth: image
	mkdir -p data
	docker run --rm --network=host -u `id -u`:`id -g` \
		-v "`pwd`/data:/var/lib/mopidy" \
		--entrypoint=/usr/local/bin/gstspotify-auth \
		ghcr.io/mgoltzsche/mopidy:dev \
		/var/lib/mopidy/spotify/credentials-cache
