# Task 42 isolated tests
From repository root, run only local Swift interpreters (no app build, no network):

```sh
cat release-preflight/task42/route-test-prefix.swift.txt clean-discovery-app/AutoHotspotRoute42.swift release-preflight/task42/route-test-suffix.swift.txt > /tmp/route42.swift
swift /tmp/route42.swift
cat clean-discovery-app/RuntimeOwnership34.swift release-preflight/task42/ownership-tests.swift.txt > /tmp/ownership42.swift
swift /tmp/ownership42.swift
```
The first uses copied minimal model definitions and exact selector source; the second uses exact ownership source. Neither tests native sockets, app integration or Apple SDK. Logs record actual execution on Linux.
