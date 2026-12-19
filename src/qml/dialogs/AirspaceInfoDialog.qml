/***************************************************************************
 *   Copyright (C) 2026 by Stefan Kebekus                                  *
 *   stefan.kebekus@gmail.com                                              *
 *                                                                         *
 *   This program is free software; you can redistribute it and/or modify  *
 *   it under the terms of the GNU General Public License as published by  *
 *   the Free Software Foundation; either version 3 of the License, or     *
 *   (at your option) any later version.                                   *
 *                                                                         *
 *   This program is distributed in the hope that it will be useful,       *
 *   but WITHOUT ANY WARRANTY; without even the implied warranty of        *
 *   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the         *
 *   GNU General Public License for more details.                          *
 *                                                                         *
 *   You should have received a copy of the GNU General Public License     *
 *   along with this program; if not, write to the                         *
 *   Free Software Foundation, Inc.,                                       *
 *   59 Temple Place - Suite 330, Boston, MA  02111-1307, USA.             *
 ***************************************************************************/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Material
import QtQuick.Layouts

import akaflieg_freiburg.enroute
import "../items"

// Short overview of the VFR rules in an airspace of the given category: clearance,
// radio, transponder, visibility and distance from clouds, speed limit and
// cruising levels. Opened from the category box of AirspaceDelegate.
//
// The texts are German on purpose: they summarize the German rules (SERA,
// LuftVO, AIP Germany) and are meant for pilots flying in Germany.
CenteringDialog {
    id: dlg

    // Category of the airspace, as in Airspace.CAT ("C", "CTR", "RMZ", …)
    property string category: ""
    // Name of the airspace, shown below the title
    property string airspaceName: ""

    modal: true
    standardButtons: Dialog.Close

    // Visibility and distance from clouds in airspaces C, D and E
    readonly property var vmcCDE: [
        ["Flugsicht", "8 km ab FL 100, darunter 5 km"],
        ["Wolkenabstand", "1500 m horizontal, 300 m (1000 ft) vertikal"]
    ]
    readonly property var speed250: ["Geschwindigkeit", "max. 250 kt IAS unterhalb FL 100"]
    readonly property var semicircle: ["Halbkreisflugregel",
        "Im Reiseflug mehr als 3000 ft über Grund: missweisender Kurs 000°–179° ungerade Tausender + 500 ft (3500, 5500 ft, FL 75 …), 180°–359° gerade Tausender + 500 ft (4500, 6500 ft, FL 85 …)"]
    readonly property var transponderE: ["Transponder",
        "Mode S für motorgetriebene Luftfahrzeuge oberhalb 5000 ft MSL bzw. 3500 ft über Grund (der höhere Wert), sonst in TMZ"]

    // Title, short description and rule rows for a category
    function info(cat: string): var {
        switch (cat) {
        case "A":
            return { title: "Luftraum A", text: "Nur IFR-Flüge. VFR-Flüge sind nicht zulässig.", rows: [] }
        case "B":
            return { title: "Luftraum B", text: "Alle Flüge werden gestaffelt. In Deutschland nicht eingerichtet.",
                     rows: [["Freigabe", "erforderlich"], ["Funk", "ständige Hörbereitschaft und Sprechfunk"],
                            ["Flugsicht", "8 km ab FL 100, darunter 5 km"], ["Wolkenabstand", "frei von Wolken"]] }
        case "C":
            return { title: "Luftraum C", text: "Kontrollierter Luftraum. VFR wird gegen IFR gestaffelt und erhält Verkehrsinformationen über andere VFR-Flüge.",
                     rows: [["Freigabe", "erforderlich, vor dem Einflug anfordern"],
                            ["Funk", "ständige Hörbereitschaft und Sprechfunk mit der Flugverkehrskontrolle"],
                            ["Transponder", "Mode S erforderlich"]].concat(dlg.vmcCDE, [dlg.speed250, dlg.semicircle]) }
        case "D":
            return { title: "Luftraum D", text: "Kontrollierter Luftraum. VFR erhält Verkehrsinformationen über alle anderen Flüge, wird aber nicht gestaffelt.",
                     rows: [["Freigabe", "erforderlich, vor dem Einflug anfordern"],
                            ["Funk", "ständige Hörbereitschaft und Sprechfunk mit der Flugverkehrskontrolle"],
                            ["Transponder", "Mode S erforderlich"]].concat(dlg.vmcCDE, [dlg.speed250, dlg.semicircle]) }
        case "CTR":
            return { title: "Kontrollzone (CTR)", text: "Luftraum D um einen Flugplatz mit Flugverkehrskontrolle, vom Boden an. Ein- und Ausflug meist über Pflichtmeldepunkte und Sichtflugstrecken.",
                     rows: [["Freigabe", "erforderlich, vor dem Einflug anfordern"],
                            ["Funk", "ständige Hörbereitschaft und Sprechfunk mit dem Turm"],
                            ["Transponder", "nicht allgemein vorgeschrieben, nur wenn die Kontrollzone zugleich TMZ ist"],
                            ["Flugsicht", "mindestens 5 km"],
                            ["Hauptwolkenuntergrenze", "mindestens 1500 ft über Grund"],
                            ["Wolkenabstand", "1500 m horizontal, 300 m (1000 ft) vertikal"],
                            ["Sonder-VFR", "mit Freigabe bei Flugsicht ab 1500 m, frei von Wolken und mit Erdsicht"],
                            dlg.speed250] }
        case "E":
            return { title: "Luftraum E", text: "Kontrollierter Luftraum, für VFR ohne Freigabe. IFR wird gestaffelt, VFR nicht: Luftraumbeobachtung und Ausweichen liegen beim Piloten.",
                     rows: [["Freigabe", "nicht erforderlich"],
                            ["Funk", "nicht vorgeschrieben (außer in RMZ/TMZ), Hörbereitschaft auf FIS empfohlen"],
                            dlg.transponderE].concat(dlg.vmcCDE, [dlg.speed250, dlg.semicircle]) }
        case "F":
            return { title: "Luftraum F", text: "Unkontrollierter Luftraum mit Flugverkehrsberatung für IFR. In Deutschland nicht eingerichtet.",
                     rows: dlg.vmcCDE.concat([dlg.speed250]) }
        case "G":
            return { title: "Luftraum G", text: "Unkontrollierter Luftraum, meist vom Boden bis 1000 ft oder 2500 ft über Grund. Keine Staffelung.",
                     rows: [["Freigabe", "nicht erforderlich"],
                            ["Funk", "nicht vorgeschrieben (außer in RMZ), Hörbereitschaft auf FIS empfohlen"],
                            ["Flugsicht", "1,5 km (bei höchstens 140 kt IAS), darüber 5 km; Hubschrauber 800 m"],
                            ["Wolkenabstand", "frei von Wolken, mit Erdsicht"],
                            dlg.speed250,
                            ["Mindesthöhe", "über Städten, Menschenansammlungen und Anlagen 1000 ft über dem höchsten Hindernis (600 m Umkreis), sonst 500 ft über Grund"]] }
        case "RMZ":
            return { title: "Funkkommunikationsgebiet (RMZ)", text: "Meist um Flugplätze ohne Kontrolle. Die Luftraumklasse darunter (meist G oder E) gilt weiter.",
                     rows: [["Funk", "vor dem Einflug Kontakt mit der zuständigen Stelle (meist Flugleiter des Platzes) aufnehmen: Kennung, Typ, Position, Höhe, Absicht"],
                            ["Hörbereitschaft", "ständig, solange man in der RMZ ist"],
                            ["Freigabe", "nicht erforderlich"]] }
        case "TMZ":
            return { title: "Transponder-Pflichtgebiet (TMZ)", text: "Die Luftraumklasse darunter gilt weiter.",
                     rows: [["Transponder", "Mode S eingeschaltet, mit Höhenübermittlung (Mode C)"],
                            ["Hörbereitschaft", "auf der angegebenen Frequenz, wenn veröffentlicht (TMZ mit Hörbereitschaft); sonst Squawk 7000 bzw. zugewiesener Code"],
                            ["Freigabe", "nicht erforderlich"]] }
        case "ATZ":
            return { title: "Flugplatzverkehrszone (ATZ)", text: "Zone um einen Flugplatz zum Schutz des Platzverkehrs.",
                     rows: [["Funk", "Kontakt mit der Flugplatzstelle vor dem Einflug, Hörbereitschaft"]] }
        case "TIZ":
        case "TIA":
            return { title: (cat === "TIZ") ? "Verkehrsinformationszone (TIZ)" : "Verkehrsinformationsgebiet (TIA)",
                     text: "Hier wird Fluginformationsdienst für den Verkehr in der Umgebung eines Flugplatzes geleistet.",
                     rows: [["Funk", "Kontakt aufnehmen und Hörbereitschaft auf der veröffentlichten Frequenz"]] }
        case "GLD":
            return { title: "Segelflugsektor", text: "Teil eines kontrollierten Luftraums, der für Segelflug ohne Freigabe freigegeben werden kann. Bei Aktivierung mit dichtem Segelflugverkehr rechnen.",
                     rows: [["Status", "Aktivierung bei FIS oder der Flugverkehrskontrolle erfragen"],
                            ["Hinweis", "nicht aktiviert gilt die Luftraumklasse ringsum (Freigabe nötig)"]] }
        case "PJE":
            return { title: "Fallschirmsprunggebiet", text: "Hier wird mit Fallschirmspringern und Absetzflugzeugen gerechnet.",
                     rows: [["Hinweis", "Aktivität bei FIS oder dem Flugplatz erfragen, Gebiet möglichst umfliegen"]] }
        case "DNG":
            return { title: "Gefahrengebiet (ED-D)", text: "Zeitweise Tätigkeiten, die für den Luftverkehr gefährlich sein können. Der Einflug ist nicht verboten.",
                     rows: [["Hinweis", "Aktivierungszeiten in AIP/NOTAM prüfen, bei FIS erfragen"]] }
        case "R":
            return { title: "Flugbeschränkungsgebiet (ED-R)", text: "Einflug ist während der Aktivierungszeiten nur mit Erlaubnis zulässig.",
                     rows: [["Erlaubnis", "von der zuständigen Stelle, meist über FIS oder die Flugverkehrskontrolle"],
                            ["Hinweis", "Aktivierungszeiten in AIP/NOTAM prüfen"]] }
        case "P":
            return { title: "Luftsperrgebiet (ED-P)", text: "Einflug verboten.", rows: [] }
        case "SUA":
            return { title: "Luftraum für besondere Nutzung", text: "Zeitweise für besondere Zwecke reserviert, etwa militärische Übungen.",
                     rows: [["Hinweis", "Aktivierung in NOTAM prüfen, bei FIS erfragen"]] }
        case "FIR":
        case "FIS":
            return { title: (cat === "FIR") ? "Fluginformationsgebiet (FIR)" : "Fluginformationsdienst (FIS)",
                     text: "Gebiet, in dem der Fluginformationsdienst Verkehrsinformationen, Wetter und Auskünfte zu Lufträumen gibt.",
                     rows: [["Funk", "freiwillig; Hörbereitschaft auf der FIS-Frequenz wird empfohlen"]] }
        case "NRA":
            return { title: "Naturschutzgebiet", text: "Schutzgebiet für Tiere und Pflanzen.",
                     rows: [["Mindesthöhe", "Überflug unterhalb 2000 ft (600 m) über Grund vermeiden, sofern nicht anders festgelegt"]] }
        }
        return { title: cat, text: "Für diese Art von Luftraum ist keine Kurzübersicht hinterlegt.", rows: [] }
    }

    readonly property var current: dlg.info(dlg.category)

    title: dlg.current.title

    DecoratedScrollView {
        anchors.fill: parent
        contentWidth: availableWidth // Disable horizontal scrolling

        ColumnLayout {
            width: dlg.availableWidth
            spacing: 0.6*dlg.font.pixelSize

            Label {
                Layout.fillWidth: true
                visible: dlg.airspaceName !== ""
                text: dlg.airspaceName
                wrapMode: Text.Wrap
                color: Global.chromeMutedTextColor
            }

            Label {
                Layout.fillWidth: true
                text: dlg.current.text
                wrapMode: Text.Wrap
            }

            Repeater {
                model: dlg.current.rows

                delegate: ColumnLayout {
                    id: row

                    required property var modelData

                    Layout.fillWidth: true
                    spacing: 0

                    Label {
                        Layout.fillWidth: true
                        text: row.modelData[0]
                        font.pixelSize: 0.8*dlg.font.pixelSize
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.5
                        font.capitalization: Font.AllUppercase
                        color: Global.chromeAccentColor
                        wrapMode: Text.Wrap
                    }
                    Label {
                        Layout.fillWidth: true
                        text: row.modelData[1]
                        wrapMode: Text.Wrap
                    }
                }
            }

            Label {
                Layout.fillWidth: true
                Layout.topMargin: 0.4*dlg.font.pixelSize
                text: "Kurzübersicht für Deutschland (SERA, LuftVO), ohne Gewähr. Maßgeblich sind AIP, NfL und NOTAM."
                wrapMode: Text.Wrap
                font.pixelSize: 0.8*dlg.font.pixelSize
                color: Global.chromeMutedTextColor
            }
        }
    }
}
