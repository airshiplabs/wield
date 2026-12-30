import Foundation

public enum ActionReplyError: LocalizedError, Equatable {
    case malformed(String)
    case unfinished
    case moreThanOneList
    case tooManySteps
    case textTooLong(step: Int)
    case missingText(step: Int)
    case unknownAction(String)
    case unknownControl(Int)
    case ambiguousControl(label: String)
    case unlabeledControl
    case controlListCut
    case lateReplace(step: Int)
    case notEditable
    case tooLong
    case takesNoText(control: Int)
    case cannotAct(reason: String)
    case noPicture
    case outsidePicture(step: Int)
    case elementStepUnavailable(reason: String)
    case typedTextTooLong(step: Int)
    case unknownKey(String)

    public var errorDescription: String? {
        switch self {
        case let .malformed(detail):
            "Wield cannot read the actions in this reply: \(detail)."
        case .unfinished:
            "The reply ended before its list of actions was complete, so Wield shows none of them."
        case .moreThanOneList:
            "The reply holds more than one list of actions, so Wield shows none of them."
        case let .textTooLong(step):
            "Step \(step) holds more than 10,000 characters of text, which is more than Wield writes in one step."
        case let .unknownAction(name):
            "Wield cannot read the actions in this reply: it does not know the action \"\(name)\"."
        case let .lateReplace(step):
            "Step \(step) replaces text after an earlier step changed text, and Wield allows one replace, before any typing."
        case .notEditable:
            "The text you pointed at is not editable, so Wield cannot replace it."
        case .tooLong:
            "The text you pointed at is longer than Wield can replace, so select a shorter part and ask again."
        case let .cannotAct(reason):
            "Wield cannot act here: \(reason)."
        case .tooManySteps:
            "The reply asks for more than 10 steps, and Wield runs at most 10 at once."
        case let .unknownControl(id):
            "The reply names control \(id), which is not in the list of controls Wield found."
        case let .ambiguousControl(label):
            "More than one control here is labeled \"\(label)\", so point at the one you mean and ask again."
        case .unlabeledControl:
            "The control has no label, so Wield cannot show you which one it would use."
        case .controlListCut:
            "The area you pointed at has more controls than Wield lists, so point at a smaller area and ask again."
        case let .missingText(step):
            "Step \(step) types no text, so Wield shows none of the steps."
        case let .takesNoText(control):
            "Control \(control) does not take text, so Wield cannot type into it."
        case .noPicture:
            "Wield has no screenshot to place this step on. Screen Recording must be on, and the connection must accept images."
        case let .outsidePicture(step):
            "Step \(step) points outside the screenshot."
        case let .elementStepUnavailable(reason):
            "Wield cannot use replace, press, or type with a control here: \(reason)."
        case let .typedTextTooLong(step):
            "Step \(step) types more than 1,000 characters with the keyboard. Wield types at most 1,000 that way."
        case let .unknownKey(name):
            "Wield does not know the key \"\(name)\"."
        }
    }
}
