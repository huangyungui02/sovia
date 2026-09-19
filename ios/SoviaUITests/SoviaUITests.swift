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
        XCTAssertFalse(app.buttons["profile.section.belief"].exists)

        let sections = [
            ("aboutMe", "About Me"), ("lifeContext", "Life Context"),
            ("currentFocus", "Current Focus"),
            ("values", "What Matters to Me"),
            ("goals", "Long-Term Goals"),
            ("desiredChanges", "Desired Changes"),
            ("tensions", "Inner Tensions"),
            ("patterns", "Behavioral Patterns"),
            ("strengths", "Abilities & Strengths"),
            ("challenges", "Constraints & Challenges"),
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

            if ["currentFocus", "values", "goals", "desiredChanges", "tensions", "patterns", "strengths", "challenges"].contains(section) {
                let deleteButtons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'profile.delete.'"))
                while deleteButtons.count > 0 {
                    deleteButtons.firstMatch.tap()
                }
                let fields = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'profile.item.'"))
                for prefix in ["First", "Second", "Deleted"] {
                    let add = app.buttons["profile.addItem"]
                    for _ in 0..<8 {
                        if add.isHittable { break }
                        app.swipeUp()
                    }
                    add.tap()
                    let field = fields.element(boundBy: fields.count - 1)
                    XCTAssertTrue(field.exists)
                    field.typeText(prefix + " UI regression " + section)
                }
                deleteButtons.element(boundBy: deleteButtons.count - 1).tap()
                fields.firstMatch.tap()
                fields.firstMatch.typeText(" edited")
                app.buttons["Save"].tap()
                XCTAssertTrue(button.waitForExistence(timeout: 3))
                XCTAssertTrue(button.label.contains("First UI regression " + section))
                XCTAssertTrue(button.label.contains("Second UI regression " + section))
                XCTAssertTrue(button.label.contains("edited"))
                XCTAssertFalse(button.label.contains("Deleted UI regression " + section))
            } else {
                app.buttons["Cancel"].tap()
            }
        }
    }

    @MainActor
    func testDailyReflectionHomeReplacesExplorationPrompts() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-hasCompletedSelfReflectionOnboarding", "YES",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Daily Reflection"].exists)
        XCTAssertTrue(app.buttons["Speak"].exists)
        XCTAssertTrue(app.buttons["Write"].exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'home.prompt.'")).firstMatch.exists)
        assertDailyCard(app)
        let english = XCTAttachment(screenshot: app.screenshot())
        english.name = "Daily Reflection home — English"
        english.lifetime = .keepAlways
        add(english)

        app.terminate()
        app.launchArguments = [
            "-hasCompletedSelfReflectionOnboarding", "YES",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
        ]
        app.launch()
        XCTAssertTrue(app.staticTexts["每日反思"].waitForExistence(timeout: 10))
        assertDailyCard(app)
        let chinese = XCTAttachment(screenshot: app.screenshot())
        chinese.name = "Daily Reflection home — Chinese"
        chinese.lifetime = .keepAlways
        add(chinese)
    }

    @MainActor
    func testMentorSettingsOpenFromHome() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-hasCompletedSelfReflectionOnboarding", "YES",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()

        let settings = app.buttons["home.mentorSettings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Sovia"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["mentor.style.warm"].exists)
        XCTAssertTrue(app.buttons["mentor.approach.explore"].exists)
        XCTAssertTrue(app.buttons["mentor.perspective.systems_thinking"].exists)

        app.buttons["mentor.style.warm"].tap()
        app.buttons["Save"].tap()
        XCTAssertTrue(settings.waitForExistence(timeout: 3))
    }

    @MainActor
    private func assertDailyCard(_ app: XCUIApplication) {
        if app.buttons["home.daily.start"].exists {
            XCTAssertTrue(app.buttons["home.daily.start"].isHittable)
            XCTAssertFalse(app.staticTexts["home.daily.result"].exists)
        } else {
            XCTAssertTrue(app.staticTexts["home.daily.result"].exists)
            XCTAssertFalse(app.buttons["home.daily.start"].exists)
        }
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
