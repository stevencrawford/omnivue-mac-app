.PHONY: build test app fetch-bin clean

build:
	swift build -c release

test:
	swift test

app: fetch-bin
	./scripts/build-app.sh

fetch-bin:
	./scripts/fetch-omnivue-bin.sh

clean:
	rm -rf .build dist
