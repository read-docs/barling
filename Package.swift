// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MenuBarPet",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "MenuBarPet", targets: ["MenuBarPet"]),
        .library(name: "PetCore", targets: ["PetCore"]),
    ],
    targets: [
        .target(name: "PetCore"),
        .executableTarget(name: "MenuBarPet", dependencies: ["PetCore"]),
        .testTarget(name: "PetCoreTests", dependencies: ["PetCore"]),
    ]
)
