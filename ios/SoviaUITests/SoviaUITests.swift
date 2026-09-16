//
//  SoviaUITests.swift
//  SoviaUITests
//
//  Created by Bruce Huang on 2026/9/11.
//

import XCTest

final class SoviaUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testProfileSectionsEditDirectlyAndShowEveryObservation() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-hasCompletedSelfReflectionOnboarding", "YES",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()
        let me = app.tabBars.buttons["Me"]
        XCTAssertTrue(me.waitForExistence(timeout: 10))
        me.tap()

        let sections = [
            ("chapter", "Current Chapter"), ("biography", "Who I Am"),
            ("values", "Core Values"), ("goals", "Goals"),
            ("patterns", "Patterns"), ("strengths", "Strengths"),
            ("challenges", "Challenges"), ("belief", "Beliefs & Philosophy"),
        ]
        for (section, title) in sections {
            let button = app.buttons["profile.section." + section]
            XCTAssertTrue(button.exists, "Empty sections must retain an edit entry point")
            for _ in 0..<8 {
                if button.isHittable { break }
                app.swipeUp()
            }
            XCTAssertTrue(button.isHittable)
            button.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 3))
            XCTAssertTrue(app.buttons["Save"].exists, "A section must open its editor directly")

            if section == "patterns" || section == "strengths" || section == "challenges" {
                let field = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch
                XCTAssertTrue(field.exists)
                field.tap()
                field.typeText("\nFirst UI regression " + section + "\nSecond UI regression " + section)
                app.buttons["Save"].tap()
                XCTAssertTrue(button.waitForExistence(timeout: 3))
                XCTAssertTrue(button.label.contains("First UI regression " + section))
                XCTAssertTrue(button.label.contains("Second UI regression " + section))
            } else {
                app.buttons["Cancel"].tap()
            }
        }
    }

    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()

        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // XCUIAutomation Documentation
        // https://developer.apple.com/documentation/xcuiautomation
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
