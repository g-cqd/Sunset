import SwiftUI

extension GapDrop {
    /// The gap above the row `row`, the `index`th of its list, in a list whose rows make room: no line, it opens into a
    /// slot when it is the gap `open` (`RowMakingRoom`), and `gapRoom` names the row under it while a drop is over it.
    init<ID: Equatable>(
        above row: ID,
        at index: Int,
        open: Int?,
        place: SectionDrop,
        tabs: TabsModel,
        layout: ShellSettings.Layout,
        gapRoom: Binding<ID?>
    ) {
        self.init(
            tabs: tabs,
            layout: layout,
            place: place,
            between: index > 0,
            line: false,
            opened: open == index ? layout.openedGap : 0
        ) { targeted in
            if targeted {
                gapRoom.wrappedValue = row
            } else if gapRoom.wrappedValue == row {
                gapRoom.wrappedValue = nil
            }
        }
    }
}
