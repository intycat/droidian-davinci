SHELL := /bin/bash

.PHONY: check device-info kernel-bootstrap kernel-build adaptation-build clean

check:
	./scripts/check-host.sh

device-info:
	./scripts/collect-device-info.sh

kernel-bootstrap:
	./scripts/bootstrap-kernel.sh

kernel-build:
	./scripts/build-kernel-docker.sh

adaptation-build:
	cd adaptation && dpkg-buildpackage -b -uc -us

clean:
	rm -rf build
