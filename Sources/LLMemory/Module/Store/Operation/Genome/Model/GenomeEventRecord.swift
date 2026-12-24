import SQLiteKit

struct GenomeEventRecord {
    // MARK: - Property
    let geneId: String
    let oldValue: Double?
    let newValue: Double
    let cause: String
    let detail: String?
    let ts: Int

    // MARK: - Initializer
    init(geneId: String, oldValue: Double?, newValue: Double, cause: String, detail: String?, ts: Int) {
        self.geneId = geneId
        self.oldValue = oldValue
        self.newValue = newValue
        self.cause = cause
        self.detail = detail
        self.ts = ts
    }

    init(_ row: Row) {
        self.init(
            geneId: row["gene_id"],
            oldValue: row["old_value"],
            newValue: row["new_value"],
            cause: row["cause"],
            detail: row["detail"],
            ts: row["ts"]
        )
    }

    // MARK: - Public
    // MARK: - Private
}
