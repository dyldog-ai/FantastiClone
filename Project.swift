import ProjectDescription

let appGroup = "group.com.dylanelliott.FantastiClone"
let qyayICloudContainer = "iCloud.com.qyay.QYay"

let infoPlist: [String: Plist.Value] = [
    "CFBundleDisplayName": "FantastiClone",
    "NSCalendarsFullAccessUsageDescription":
        "FantastiClone shows and manages your calendar events.",
    "NSRemindersFullAccessUsageDescription":
        "FantastiClone shows and manages your tasks and reminders.",
    "NSAlarmKitUsageDescription":
        "FantastiClone uses alarms for prominent event alerts.",
    "NSLocationWhenInUseUsageDescription":
        "FantastiClone uses your location to show local weather in your calendar.",
    "UIAppFonts": ["Akira Expanded Demo.otf"],
    "UILaunchScreen": [:],
    "UIApplicationSceneManifest": [
        "UIApplicationSupportsMultipleScenes": true
    ],
    // Required by QYayKit for its iCloud Drive-backed developer notes.
    "NSUbiquitousContainers": [
        qyayICloudContainer: [
            "NSUbiquitousContainerName": "QYay",
            "NSUbiquitousContainerIsDocumentScopePublic": true,
        ],
    ],
    // Google OAuth: fill in with your own client ID from Google Cloud Console.
    // The URL scheme must be the reversed client ID for the OAuth redirect to return.
    "GIDClientID": "266041064690-5ek1a6sn5f8nrpmggs58crbl9d6d5qn3.apps.googleusercontent.com",
    "CFBundleURLTypes": [
        [
            "CFBundleURLSchemes": ["com.dylanelliott.FantastiClone"]
        ]
    ],
]

let widgetInfoPlist: [String: Plist.Value] = [
    "CFBundleDisplayName": "FantastiClone",
    "NSCalendarsFullAccessUsageDescription": "FantastiClone widgets show your calendar events.",
    "NSRemindersFullAccessUsageDescription": "FantastiClone widgets show your tasks.",
    "NSLocationWhenInUseUsageDescription": "FantastiClone widgets show local weather.",
    "UIAppFonts": ["Akira Expanded Demo.otf"],
    "NSExtension": [
        "NSExtensionPointIdentifier": "com.apple.widgetkit-extension"
    ],
]

let sharedSettings: SettingsDictionary = [
    "SWIFT_VERSION": "6.0",
    "CODE_SIGN_STYLE": "Automatic",
    "DEVELOPMENT_TEAM": "6CW3378X23",
    "CODE_SIGN_IDENTITY": "Apple Development",
]

let project = Project(
    name: "FantastiClone",
    packages: [
        .local(path: "../QYayKit"),
    ],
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
                "com.apple.security.application-groups": .array([.string(appGroup)]),
                "com.apple.developer.icloud-container-identifiers": .array([.string(qyayICloudContainer)]),
                "com.apple.developer.icloud-services": .array([.string("CloudDocuments")]),
                "com.apple.developer.ubiquity-container-identifiers": .array([.string(qyayICloudContainer)]),
            ]),
            dependencies: [
                .target(name: "FantastiCloneWidgets"),
                .package(product: "QYayKit"),
            ],
            settings: .settings(
                base: sharedSettings.merging([
                    "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
                    "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
                    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                ]) { _, new in new })
        ),
        .target(
            name: "FantastiCloneWidgets",
            destinations: [.iPhone, .iPad, .mac],
            product: .appExtension,
            bundleId: "com.dylanelliott.FantastiClone.Widgets",
            deploymentTargets: .multiplatform(iOS: "18.0", macOS: "15.0"),
            infoPlist: .extendingDefault(with: widgetInfoPlist),
            buildableFolders: [
                "FantastiCloneWidgets/Sources",
                "FantastiCloneWidgets/Resources",
            ],
            entitlements: .dictionary([
                "com.apple.security.app-sandbox": true,
                "com.apple.security.network.client": true,
                "com.apple.security.personal-information.calendars": true,
                "com.apple.security.application-groups": .array([.string(appGroup)]),
            ]),
            dependencies: [],
            settings: .settings(base: sharedSettings)
        ),
        .target(
            name: "FantastiCloneTests",
            destinations: [.iPhone, .iPad, .mac],
            product: .unitTests,
            bundleId: "com.dylanelliott.FantastiCloneTests",
            deploymentTargets: .multiplatform(iOS: "18.0", macOS: "15.0"),
            infoPlist: .default,
            buildableFolders: [
                "FantastiCloneTests/Sources"
            ],
            dependencies: [.target(name: "FantastiClone")]
        ),
    ]
)
