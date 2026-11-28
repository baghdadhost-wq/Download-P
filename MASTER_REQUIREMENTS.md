# Download-P requirements baseline

Standalone universal iPhone/iPad downloader using Swift and SwiftUI. No mandatory external service. Support authorized sources only; no DRM circumvention. Prioritize safe parallel downloads, dynamic segmentation, background continuity and durable recovery. All listed objectives are required targets subject to documented platform feasibility.

## infrastructure
- Audit existing repository and preserve user changes
- Select supported OS versions and document API availability
- Configure Swift modules and dependency injection
- Define persistent download state machine
- Implement transactional metadata storage and migrations
- Configure diagnostic logging with secret redaction
- Configure build and test baseline
- Define requirement traceability and architecture decisions

## download-engine
- Probe server capabilities using HEAD and bounded GET
- Validate HTTP Range and Content-Range responses
- Implement single-stream download including unknown length
- Implement parallel byte-range requests
- Configure 1 to 32 concurrent requests per file
- Enforce global and per-host concurrency limits
- Reuse connections through session pooling
- Persist segment files with bounded memory
- Merge segments in byte order using streaming IO
- Verify file length and reference hashes
- Support large files and disk capacity checks
- Calculate instantaneous average and peak speed
- Calculate ETA and downloaded remaining bytes
- Run multiple downloads concurrently
- Support HTTP redirects and safe filenames
- Implement adaptive concurrency
- Support verified mirror sources and failover
- Handle HTTP 1.1 2 and 3 negotiation

## resume-recovery
- Implement pause and resume state transitions
- Persist range offsets and validators
- Validate ETag Last-Modified and If-Range on resume
- Replace expired signed URLs after identity validation
- Recover from network loss and network changes
- Implement exponential backoff with jitter and Retry-After
- Classify HTTP 401 403 404 408 416 429 and 5xx errors
- Detect stalled requests and timeouts
- Recover from app crash using recovery journal
- Recover state after device restart
- Handle disk exhaustion without losing valid segments
- Detect corrupt segments and retry independently
- Provide manual retry and actionable error diagnostics

## dynamic-segmentation
- Model nonoverlapping byte interval ownership
- Choose adaptive initial chunk sizes
- Measure per-request throughput and latency
- Detect slow or stalled segments
- Implement dynamic work stealing from unfinished ranges
- Safely cancel or bound active requests before splitting
- Rebalance idle workers without duplicate writes
- Persist atomic range ownership changes
- Verify full coverage before final merge
- Tune concurrency when additional requests reduce throughput
- Provide fixed-range fallback for background transfers
- Benchmark dynamic versus fixed segmentation

## background-execution
- Configure background URLSession with stable identifiers
- Reconnect system-owned tasks on app launch
- Handle background session completion callbacks
- Persist task-to-segment mappings before scheduling
- Implement background range requests where supported
- Reconcile foreground and background ownership safely
- Handle app suspension and screen locking
- Handle system termination and relaunch
- Document force quit and reboot limitations
- Integrate BGTaskScheduler and BGProcessingTask
- Evaluate BGAppRefreshTask and BGContinuedProcessingTask availability
- Deliver local completion and failure notifications
- Test network transitions during background transfers
- Validate background media transfer with supported APIs

## queues
- Create named persistent queues
- Move downloads between queues
- Implement manual ordering and priority levels
- Start pause and resume individual queues
- Configure per-queue concurrent download limits
- Implement fair scheduling and prevent starvation
- Support task dependencies and separate sync queues
- Import and export queue definitions
- Implement global pause and resume
- Persist independent queue settings

## speed-control
- Implement foreground token bucket throttling
- Configure per-file queue and global speed limits
- Track daily weekly and monthly app data usage
- Enforce configurable data quotas
- Monitor network changes with NWPathMonitor
- Implement Wi-Fi only and cellular policies
- Respect constrained and expensive network settings
- Implement battery data saving maximum and adaptive profiles
- Detect throughput bottlenecks
- Document background throttling limitations

## file-management
- Implement automatic and custom file categories
- Configure save paths and temporary storage
- Integrate Files and document picker
- Persist authorized security-scoped access
- Support external storage and file providers
- Implement rename copy move delete and folders
- Implement multi-selection and drag and drop
- Implement file properties search sort and filters
- Maintain download history
- Integrate Quick Look and media previews
- Preview remote ZIP directory using supported ranges
- Extract and create supported archives safely
- Calculate SHA-256 SHA-512 and legacy MD5
- Detect duplicate files and filename conflicts
- Track disk usage and safely clean temporary files
- Share and open completed files in other apps
- Implement configurable classification rules

## authentication
- Store credentials and tokens in Keychain
- Implement per-origin authentication profiles
- Support Basic and Digest authentication
- Evaluate NTLM Kerberos and Negotiate support
- Support bearer tokens API keys and OAuth flows
- Support custom headers User-Agent and Referer
- Transfer authorized browser cookies safely
- Refresh expired sessions and signed URLs
- Manage proxy credentials
- Delete saved credentials and sessions
- Prevent credential leakage across redirects

## security
- Enforce TLS certificate validation and secure defaults
- Sanitize filenames and prevent path traversal
- Prevent Zip Slip and archive bombs
- Restrict writes to authorized locations
- Verify reference hashes and digital signatures
- Evaluate supported malware scanning integrations
- Offer consent-based external reputation checks
- Redact secrets in logs and diagnostic exports
- Review dependency licenses and vulnerabilities
- Protect local API with authentication and request validation
- Prevent unauthorized file access and SSRF through remote interfaces
- Document privacy and consent policies

## browser
- Build WKWebView browser navigation
- Implement tabs bookmarks and history
- Implement private browsing and desktop user agent
- Detect downloadable responses and Content-Disposition
- Capture supported browser download events
- Extract accessible links and media candidates
- Implement safe JavaScript bridge
- Support clipboard link detection with consent
- Implement share extension link intake
- Evaluate Safari Web Extension integration
- Support custom URL schemes and Universal Links
- Implement extension and site inclusion exclusion filters
- Support keyboard shortcuts and manual download override
- Preserve authorized browser session context
- Handle redirect and intermediate download pages

## interface
- Build adaptive SwiftUI navigation for phone and tablet
- Build downloads list and detailed task view
- Display segment progress and active request states
- Display speed chart ETA size and resume support
- Build queue management and advanced settings screens
- Implement search filters sorting and context menus
- Implement list grid and table layouts
- Support light dark and system appearance
- Support Arabic English localization and RTL
- Support Dynamic Type and VoiceOver
- Support portrait landscape and resizable windows
- Support iPad multiwindow and multitasking
- Implement keyboard shortcuts and haptics
- Implement toolbar column theme and icon customization where supported
- Implement notification and sound settings
- Evaluate Live Activities Dynamic Island and widgets
- Optimize rendering for thousands of tasks
- Provide simple and advanced modes and actionable errors

## media
- Detect accessible direct media URLs and floating download action
- List available media formats quality and bitrate
- Support direct video and audio file downloads
- Parse unprotected HLS master and media playlists
- Parse unprotected DASH manifests
- Select audio video and subtitle tracks
- Download media segments concurrently with recovery
- Merge supported audio and video tracks
- Support audio-only video-only and subtitles
- Estimate media size when metadata permits
- Integrate AVFoundation and compatible licensed libraries
- Verify output media integrity and preview playback
- Reject DRM-protected or unauthorized content

## scheduler
- Persist start stop and weekly recurring schedules
- Implement scheduled queue execution
- Implement periodic file synchronization with validators
- Apply Wi-Fi charging battery and disk conditions
- Integrate system background scheduling with best-effort timing
- Notify schedule start completion and failure
- Evaluate shutdown and network disconnect availability and document limits

## site-grabber
- Implement bounded authorized website crawling
- Extract HTML CSS JavaScript images audio video and documents
- Resolve relative URLs and deduplicate resources
- Enforce depth domain path extension size and count filters
- Prevent crawl loops and respect server limits
- Preserve directory structure and rewrite offline links
- Persist crawl projects and resume interrupted crawls
- Implement differential updates and scheduled refresh
- Provide offline preview and resource selection

## batch
- Parse multiline and clipboard URLs
- Import and export TXT CSV and JSON lists
- Extract URLs from supported pages and documents
- Generate numeric alphabetic patterns with zero padding
- Validate deduplicate and preview batch links
- Apply queue category and save path to batch
- Create thousands of tasks without blocking UI
- Save reusable batch definitions

## protocols
- Define protocol adapter interface and capability flags
- Implement HTTP HTTPS adapter with redirects and custom headers
- Verify IPv4 IPv6 DNS and TLS behavior
- Evaluate HTTP HTTPS and SOCKS proxy support
- Implement FTP adapter where feasible
- Implement FTPS adapter with certificate validation
- Implement SFTP with host key verification
- Implement WebDAV browsing and downloads
- Evaluate legacy MMS feasibility
- Support protocol-specific resume and directory listing
- Test actual protocol support and hide unavailable options

## universal-sources
- Define generic source adapter and capability discovery
- Support direct temporary signed and authenticated links
- Support authorized repository and directory listings
- Download selected or complete directory trees
- Parse generic manifest and index dependencies
- Support revision branch and version selection where exposed
- Display remote file sizes and reference hashes
- Support authorized cloud storage through public interfaces
- Support local and remote file servers
- Verify identical content before combining mirror ranges
- Ensure core works without mandatory external services

## system-integration
- Implement App Intents and Shortcuts actions
- Evaluate Siri integration
- Configure app groups for extensions
- Integrate share sheet and external link intake
- Implement import export and backup restore settings
- Evaluate startup CLI scripting and update mechanisms within OS limits
- Implement local notifications and file opening integration

## remote-api
- Define versioned REST API and OpenAPI contract
- Implement authenticated task creation and status endpoints
- Implement pause resume delete and queue endpoints
- Implement speed settings and statistics endpoints
- Implement rate limits and safe local binding
- Test API authorization and malformed inputs
- Evaluate webhooks and background server limitations

## advanced
- Evaluate licensed BitTorrent library and platform constraints
- Implement torrent and magnet metadata intake
- Implement torrent file selection and piece verification
- Implement tracker DHT peer exchange and peer management where supported
- Implement torrent speed limits and resume state
- Build responsive authenticated web dashboard
- Display live download and resource statistics
- Implement remote device pairing and local discovery
- Evaluate secure external remote access with explicit opt-in
- Design authorized distributed range coordination
- Implement distributed integrity checks and recovery
- Implement intelligent file classification with deterministic fallback
- Implement network diagnostics and connection recommendations
- Implement natural language download management with confirmation
- Evaluate local AI and Apple Intelligence availability
- Keep AI optional and protect user data
- Prepare reusable Swift package and future macOS compatibility

## performance
- Measure throughput at 1 2 4 8 16 and 32 requests
- Measure fixed versus dynamic segmentation
- Profile memory and streaming buffer sizes
- Profile CPU battery and thermal behavior
- Optimize disk IO and database operations
- Throttle UI updates and profile large lists
- Handle memory pressure and thermal state
- Benchmark startup and recovery time
- Record reproducible performance baselines without invented results

## testing
- Build deterministic local HTTP range test server
- Simulate malformed ranges redirects and changing validators
- Simulate network failures timeouts and slow workers
- Test concurrency cancellation and interval invariants
- Test large files unknown lengths and disk exhaustion
- Test crash recovery and database corruption handling
- Test authentication and credential redaction
- Test background lock suspension termination and restart on devices
- Test media manifests and merged output
- Test queues scheduler batch and crawler integration
- Test supported protocols and generic sources
- Test Arabic RTL accessibility and adaptive UI
- Test remote API security and archive safety
- Run regression stress performance and end-to-end suites

## build-distribution
- Configure Xcode targets schemes and deployment versions
- Configure Info.plist entitlements and background capabilities
- Configure extension targets and app groups
- Configure Debug Release and signing without secrets
- Set up CI build and test workflows on suitable runners
- Document Xcode build archive and IPA export
- Review privacy manifests licenses and distribution requirements
- Verify actual build and record unavailable signing or device tests

## final-audit
- Audit every requirement against code and test evidence
- Review architecture security and unresolved defects
- Verify background limitations on supported devices
- Review all blocked and platform-limited requirements
- Finalize README architecture decisions and limitations
- Produce release readiness report and stable Git checkpoint