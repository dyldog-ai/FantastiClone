import ProjectDescription

let infoPlist: [String: Plist.Value] = [
    "CFBundleDisplayName": "FantastiClone",
    "NSCalendarsFullAccessUsageDescription": "FantastiClone shows and manages your calendar events.",
    "NSRemindersFullAccessUsageDescription": "FantastiClone shows and manages your tasks and reminders.",
    "NSLocationWhenInUseUsageDescription": "FantastiClone uses your location to show local weather in your calendar.",
    "UILaunchScreen": [:],
    "UIApplicationSceneManifest": [
        "UIApplicationSupportsMultipleScenes": true,
    ],
]

let project = Project(
    name: "FantastiClone",
    targets: [
        .target(
            name: "FantastiClone",
            destinations: [.iPhone, .iPad, .mac],
            product: .app,
            bundleId: "com.dylanelliott.FantastiClone",
            deploymentTargets: .multiplatform(iOS: "18.0", macOS: "15.0"),
            infoPlist: .extendingDefault(with: infoPlist),
            buildableFolders: [
                "FantastiClone/Sources",
                "FantastiClone/Resources",
            ],
            entitlements: .dictionary([
                "com.apple.security.app-sandbox": true,
                "com.apple.security.network.client": true,
                "com.apple.security.personal-information.calendars": true,
            ]),
            settings: .settings(base: [
                "SWIFT_VERSION": "6.0",
                "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
                "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
                "CODE_SIGN_IDENTITY": "-",
                "CODE_SIGNING_REQUIRED": "NO",
            ])
        ),
        .target(
            name: "FantastiCloneTests",
            destinations: [.iPhone, .iPad, .mac],
            product: .unitTests,
            bundleId: "com.dylanelliott.FantastiCloneTests",
            deploymentTargets: .multiplatform(iOS: "18.0", macOS: "15.0"),
            infoPlist: .default,
            buildableFolders: [
                "FantastiCloneTests/Sources",
            ],
            dependencies: [.target(name: "FantastiClone")]
        ),
    ]
)
