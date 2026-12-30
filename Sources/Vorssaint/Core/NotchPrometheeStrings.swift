// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct NotchPrometheeStrings {
    let activity: String
    let activityHint: String
    /// Read aloud after the app's name.
    let running: String
    let paused: String
}

extension FeatureStrings {
    static func notchPromethee(_ language: AppLanguage) -> NotchPrometheeStrings {
        switch language {
        case .enUS: return NotchPrometheeStrings(
            activity: "Show Promethee in the closed island",
            activityHint: "A focus session running in Promethee appears beside the camera with its time. Nothing shows while Promethee is closed.",
            running: "session running",
            paused: "session paused")
        case .nl: return NotchPrometheeStrings(
            activity: "Toon Promethee in het gesloten eiland",
            activityHint: "Een lopende focussessie in Promethee verschijnt met de verstreken tijd naast de camera. Als Promethee gesloten is, verschijnt er niets.",
            running: "sessie bezig",
            paused: "sessie gepauzeerd")
        case .ptBR: return NotchPrometheeStrings(
            activity: "Mostrar o Promethee na ilha fechada",
            activityHint: "Uma sessão de foco em andamento no Promethee aparece ao lado da câmera com o tempo decorrido. Nada aparece com o Promethee fechado.",
            running: "sessão em andamento",
            paused: "sessão em pausa")
        case .tr: return NotchPrometheeStrings(
            activity: "Promethee’yi kapalı adada göster",
            activityHint: "Promethee’de süren odak oturumu, geçen süresiyle kameranın yanında görünür. Promethee kapalıyken hiçbir şey görünmez.",
            running: "oturum sürüyor",
            paused: "oturum duraklatıldı")
        case .ru: return NotchPrometheeStrings(
            activity: "Показывать Promethee в закрытом острове",
            activityHint: "Текущий сеанс фокусировки в Promethee появляется рядом с камерой с прошедшим временем. Когда Promethee закрыт, ничего не показывается.",
            running: "сеанс идёт",
            paused: "сеанс на паузе")
        case .es: return NotchPrometheeStrings(
            activity: "Mostrar Promethee en la isla cerrada",
            activityHint: "Una sesión de concentración en curso en Promethee aparece junto a la cámara con el tiempo transcurrido. No aparece nada si Promethee está cerrado.",
            running: "sesión en curso",
            paused: "sesión en pausa")
        case .sk: return NotchPrometheeStrings(
            activity: "Zobraziť Promethee v zatvorenom Dynamic Island",
            activityHint: "Prebiehajúca relácia sústredenia v Promethee sa zobrazí vedľa kamery s uplynutým časom. Keď je Promethee zatvorený, nezobrazí sa nič.",
            running: "relácia prebieha",
            paused: "relácia pozastavená")
        case .cs: return NotchPrometheeStrings(
            activity: "Zobrazit Promethee v zavřeném Dynamic Island",
            activityHint: "Probíhající relace soustředění v Promethee se zobrazí vedle kamery s uplynulým časem. Když je Promethee zavřený, nezobrazí se nic.",
            running: "relace probíhá",
            paused: "relace pozastavena")
        case .de: return NotchPrometheeStrings(
            activity: "Promethee in der geschlossenen Insel zeigen",
            activityHint: "Eine laufende Fokussitzung in Promethee erscheint mit der verstrichenen Zeit neben der Kamera. Ist Promethee geschlossen, erscheint nichts.",
            running: "Sitzung läuft",
            paused: "Sitzung pausiert")
        case .fr: return NotchPrometheeStrings(
            activity: "Afficher Promethee dans l’île fermée",
            activityHint: "Une session de concentration en cours dans Promethee apparaît à côté de la caméra avec le temps écoulé. Rien ne s’affiche si Promethee est fermé.",
            running: "session en cours",
            paused: "session en pause")
        case .it: return NotchPrometheeStrings(
            activity: "Mostra Promethee nell’isola chiusa",
            activityHint: "Una sessione di concentrazione in corso in Promethee appare accanto alla fotocamera con il tempo trascorso. Se Promethee è chiuso non appare nulla.",
            running: "sessione in corso",
            paused: "sessione in pausa")
        case .ja: return NotchPrometheeStrings(
            activity: "閉じた島にPrometheeを表示",
            activityHint: "Prometheeで実行中の集中セッションが、経過時間とともにカメラの横に表示されます。Prometheeが終了しているときは何も表示されません。",
            running: "セッション実行中",
            paused: "セッション一時停止中")
        case .ko: return NotchPrometheeStrings(
            activity: "닫힌 섬에 Promethee 표시",
            activityHint: "Promethee에서 진행 중인 집중 세션이 경과 시간과 함께 카메라 옆에 표시됩니다. Promethee가 종료되어 있으면 아무것도 표시되지 않습니다.",
            running: "세션 진행 중",
            paused: "세션 일시 정지됨")
        case .uk: return NotchPrometheeStrings(
            activity: "Показувати Promethee в закритому острівці",
            activityHint: "Поточний сеанс зосередження в Promethee з’являється біля камери з часом, що минув. Коли Promethee закрито, нічого не показується.",
            running: "сеанс триває",
            paused: "сеанс на паузі")
        case .zhHans: return NotchPrometheeStrings(
            activity: "在收起的岛中显示 Promethee",
            activityHint: "Promethee 中正在进行的专注会话会显示在摄像头旁，并附上已用时间。Promethee 关闭时不显示任何内容。",
            running: "会话进行中",
            paused: "会话已暂停")
        case .zhTW: return NotchPrometheeStrings(
            activity: "在收合的島中顯示 Promethee",
            activityHint: "Promethee 中進行中的專注工作階段會顯示在相機旁並附上經過時間。Promethee 關閉時不會顯示任何內容。",
            running: "工作階段進行中",
            paused: "工作階段已暫停")
        case .zhHK: return NotchPrometheeStrings(
            activity: "在收合的島中顯示 Promethee",
            activityHint: "Promethee 中進行中的專注時段會顯示在相機旁並附上經過時間。Promethee 關閉時不會顯示任何內容。",
            running: "時段進行中",
            paused: "時段已暫停")
        case .ca: return NotchPrometheeStrings(
            activity: "Mostra Promethee a la Dynamic Island tancada",
            activityHint: "Una sessió de concentració en curs a Promethee apareix al costat de la càmera amb el temps transcorregut. No apareix res si Promethee està tancat.",
            running: "sessió en curs",
            paused: "sessió en pausa")
        }
    }
}
