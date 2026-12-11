# ER図

issue9-screen-design の db/schema.rb とモデルに基づく主要項目。作成・更新日時等は省略。

```mermaid
erDiagram
  EMPLOYEES ||--o{ TIMECARDS : has_many
  TIMECARDS ||--o{ ACTIVE_STORAGE_ATTACHMENTS : attaches
  ACTIVE_STORAGE_BLOBS ||--o{ ACTIVE_STORAGE_ATTACHMENTS : referenced
  ACTIVE_STORAGE_BLOBS ||--o{ ACTIVE_STORAGE_VARIANT_RECORDS : variants
  EMPLOYEES {
    integer id PK
    string employee_code
    string name
    string pin_digest
  }
  TIMECARDS {
    integer id PK
    integer employee_id FK
    date work_date
    datetime clock_in
    datetime clock_out
    integer break_minutes
    datetime break_started_at
    datetime break_until
    string note
  }
  ACTIVE_STORAGE_ATTACHMENTS {
    integer id PK
    string name
    string record_type
    bigint record_id
    bigint blob_id FK
    datetime created_at
  }
  ACTIVE_STORAGE_BLOBS {
    integer id PK
    string key
    string filename
    string content_type
    bigint byte_size
    string service_name
  }
  ACTIVE_STORAGE_VARIANT_RECORDS {
    integer id PK
    bigint blob_id FK
    string variation_digest
  }
```

・添付はポリモーフィック関連で、Timecard の写真名は clock_in_photo / clock_out_photo。
・スタッフIDとスタッフ別勤務日の重複はモデルで検証。現時点のDBには対応するユニークインデックスがない。
・休憩分数のDB初期値は未設定。打刻時に0を設定する。
・勤務時間と状態は保存せず計算する。
