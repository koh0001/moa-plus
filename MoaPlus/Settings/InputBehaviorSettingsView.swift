// InputBehaviorSettingsView.swift
// MoaPlus

import SwiftUI

struct InputBehaviorSettingsView: View {
    @ObservedObject private var settings = KeyboardSettings.shared

    var body: some View {
        List {
            Section {
                Toggle("괄호 자동 닫기", isOn: $settings.autoBracketEnabled)
            } footer: {
                Text("( [ { 등 여는 괄호 입력 시 닫는 괄호를 자동 삽입하고 커서를 가운데에 놓습니다.")
            }

            Section {
                Toggle("괄호 입력 후 글자 자판으로", isOn: $settings.returnToLettersAfterBracket)
            } footer: {
                Text("기호 자판(!#1)에서 괄호를 누르면 바로 원래 한글·영문 자판으로 돌아갑니다. 괄호 자동 닫기와 함께 켜면 ( ) 안에 바로 글자를 칠 수 있습니다.")
            }

            Section {
                Toggle("더블 스페이스로 마침표 입력", isOn: $settings.periodOnDoubleSpaceEnabled)
            } footer: {
                Text("글자 뒤에서 스페이스를 두 번 누르면 마침표와 공백(. )으로 바꿉니다.")
            }

            Section {
                Toggle("겹받침 오타 자동 교정", isOn: $settings.doubleFinalTypoFixEnabled)
            } footer: {
                Text("겹받침을 치다 손가락이 미끄러져 생기는 오타를 고칩니다(모갓 → 몫, 어밧 → 없, 바록 → 밝). 글자가 확정될 때 정해진 33가지만 바꿉니다. '하이록스'처럼 같은 글자가 든 낱말도 바뀔 수 있습니다.")
            }

            Section {
                Toggle("단어 추천", isOn: $settings.wordSuggestionEnabled)
            } footer: {
                Text("입력 중인 단어의 완성 후보를 키보드 위 줄에 보여 줍니다. 후보를 누르면 그 단어와 공백이 들어갑니다. 켜면 키보드가 후보 줄만큼 높아지며, 이메일·주소·숫자 입력란에서는 나타나지 않습니다.")
            }

            Section {
                Toggle("영문 문장 첫 글자 대문자", isOn: $settings.englishAutoCapitalizeEnabled)
                Toggle("영문 키 길게 눌러 대문자", isOn: $settings.englishLongPressUppercaseEnabled)
            } header: {
                Text("영문")
            } footer: {
                Text("문장 첫 글자 대문자를 켜면 문장이 시작될 때(빈 칸이거나 . ! ? 뒤) 시프트가 자동으로 켜집니다. 이메일·비밀번호처럼 대문자를 원하지 않는 입력란에서는 동작하지 않습니다. 길게 눌러 대문자는 시프트를 누르지 않고도 q~m 키를 꾹 눌러 대문자를 입력합니다.")
            }

            Section {
                Toggle("스페이스 드래그로 커서 이동", isOn: $settings.cursorMoveBySpaceDragEnabled)
                if settings.cursorMoveBySpaceDragEnabled {
                    Picker("연속 이동 속도", selection: $settings.cursorRepeatSpeed) {
                        Text("느림").tag(0)
                        Text("보통").tag(1)
                        Text("빠름").tag(2)
                    }
                    .pickerStyle(.segmented)
                }
            } footer: {
                Text("스페이스바를 길게 누른 채 드래그하면 커서가 좌우로 이동합니다. 바 양쪽 끝(15%)까지 밀고 유지하면 그 방향으로 연속 이동하며, 속도는 위에서 조절합니다.")
            }

            Section {
                Toggle("마지막 모드 기억", isOn: $settings.rememberLastKeyboardMode)
            } footer: {
                Text("키보드를 닫았다 다시 열 때 마지막으로 쓴 한글/영문 모드를 유지합니다. 끄면 항상 한글로 시작합니다.")
            }
        }
        .navigationTitle("입력 동작")
    }
}

#Preview {
    NavigationStack {
        InputBehaviorSettingsView()
    }
}
