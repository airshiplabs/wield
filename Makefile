.PHONY: app run stop test bench check install-hooks e2e verify verify-regression verify-voice verify-app verify-site verify-scripts verify-up verify-down

app:
	scripts/bundle.sh

run: app stop
	until open build/Wield.app 2>/dev/null; do sleep 0.2; done

stop:
	-pkill -x Wield
	while pgrep -x Wield >/dev/null; do sleep 0.1; done

check: test

install-hooks:
	scripts/install-git-hooks.sh

test:
	scripts/check-zizmor.sh
	scripts/test-zizmor-hook.sh
	swift test -j 2 --disable-keychain --force-resolved-versions

bench:
	scripts/bench.sh $(if $(filter 1,$(WRITE_RESULTS)),--write-results)

e2e:
	scripts/e2e.sh

verify: verify-regression
	scripts/check-zizmor.sh
	scripts/test-zizmor-hook.sh

verify-regression:
	python3 scripts/verify/regression_matrix.py

verify-voice:
	mkdir -p build
	find Sources/WieldCore -name '*.swift' -print0 | xargs -0 swiftc -swift-version 6 -parse-as-library evals/VoiceApproval.swift -o build/verify-voice
	build/verify-voice

verify-app:
	scripts/verify/build.sh
	python3 scripts/verify/voice_audio.py
	app_status=0; scripts/verify/app.py || app_status=$$?; \
	env -u WIELD_TAKE_DESKTOP scripts/verify/mcp.py || exit $$?; \
	exit $$app_status

verify-site:
	scripts/verify/site.py

verify-scripts:
	scripts/verify/scripts.py

verify-up:
	scripts/verify/build.sh
	scripts/verify/session.py up

verify-down:
	scripts/verify/session.py down
