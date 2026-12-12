import QtQml
import "AgentEvidence.js" as Evidence

// One store per application window. The bridge emits eventsChanged followed by
// stateChanged for a single event. Publish the latest complete state once per
// event-loop turn, without retaining an extra copy of raw commands or tool data.
QtObject {
    id: root
    objectName: "agentEvidenceStore"
    required property QtObject source
    property var current: Evidence.snapshot([], [], false)
    property int revision: 0

    property bool scheduled: false
    property bool eventsDirty: true
    property string previousCatalog: ""

    function request(eventsChanged) {
        if (eventsChanged)
            eventsDirty = true
        if (!scheduled) {
            scheduled = true
            Qt.callLater(root.refresh)
        }
    }

    function refresh() {
        scheduled = false
        if (!source)
            return
        const catalog = source.agents || []
        const running = source.running
        const signature = JSON.stringify([running, catalog.map(function(role) {
            return role && [role.name, role.role, role.roleRu, role.group, role.stage, role.status]
        })])
        // State also changes on unrelated preferences. Event notifications
        // always win, including equal-length replacements at the 250-row cap.
        if (!eventsDirty && signature === previousCatalog)
            return
        previousCatalog = signature
        eventsDirty = false
        current = Evidence.snapshot(source.events, catalog, running)
        ++revision
    }

    onSourceChanged: request(true)
    readonly property Connections notifications: Connections {
        target: root.source
        function onEventsChanged() { root.request(true) }
        function onStateChanged() { root.request(false) }
    }
}
