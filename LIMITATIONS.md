# LIMITATIONS

Record OS version, documented restriction, source, workaround and required device tests.

## Supported targets (T00-002)
| Surface | Deployment and API decision | Verification boundary |
|---|---|---|
| DownloadP and Share | iOS/iPadOS 17 minimum, iPhone and iPad device families. The extension only writes to the explicitly entitled App Group. | project.yml sets both targets; physical signing and device confirmation pending. |
| Swift package client | iOS 17 and macOS 13 minimum. Only REST and deep-link bridge are distributed by this package. | Package.swift specifies the floors. |
| Transfers | Background URLSession for HTTP transfers and AVAssetDownloadURLSession for eligible HLS. A durable manifest lets launches reconcile outstanding work. | Switching apps, lock, system termination, user force quit and reboot have separate acceptance cases. A user force quit cancels system transfers; reopen to recover. |
| Exact scheduling and ongoing services | earliestBeginDate requests a lower bound. REST/SFTP/FTP, crawling and export require process execution time. | Existing code does not request a permanent daemon, device shutdown or disconnection of system networking. |
| Newer processing APIs | BGContinuedProcessingTask requires a newer SDK/runtime than the deployment floor. Keep existing transport path for iOS 17; isolate future use under availability checks. | No unconditional reference in current code. BGTaskScheduler, continued processing and device tests remain separate tasks. |
| Legacy FTP | The Core Foundation FTP APIs are deprecated. SFTP already provides an authenticated alternative. | Compile and verify the real FTP path separately; do not infer server compatibility from compilation. |

[Apple background transfers](https://developer.apple.com/documentation/foundation/downloading-files-in-the-background) · [Cancellation reasons](https://developer.apple.com/documentation/foundation/url-session-background-task-cancellation-reasons) · [Long-running processing](https://developer.apple.com/documentation/backgroundtasks/performing-long-running-tasks-on-ios-and-ipados/) · [FTP stream](https://developer.apple.com/documentation/cfnetwork/cfreadstreamcreatewithftpurl(_:_:))
