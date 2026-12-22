# 课程版 ER

逻辑实体名与 SQL 对应。表名统一小写下划线，避免跨平台大小写差异。实线表示依赖，基数以符号为准。

```mermaid
erDiagram
    Center ||--o{ Laboratory : contains
    Supervisor ||--o| Laboratory : manages
    Laboratory ||--o{ Technician : employs
    Laboratory ||--o{ Instrument : houses
    Instrument_Category ||--o{ Instrument : classifies
    Technician ||--o{ Qualification : holds
    Instrument_Category ||--o{ Qualification : requires
    Qualification ||--o{ Qualification_Audit : tracks
    Supervisor o|--o| System_User : login
    Technician o|--o| System_User : login
    Reservation o|--o{ Incident : involves
    System_User ||--o{ Qualification_Audit : records
    Research_Group ||--o{ Applicant_Group : includes
    Applicant ||--o{ Applicant_Group : joins
    Applicant_Group ||--o{ Reservation : requests
    Instrument ||--o{ Reservation : allocated
    Technician o|--o{ Reservation : executes
    Instrument ||--o{ Maintenance : scheduled
    Instrument ||--o{ Incident : affected
    Technician o|--o{ Incident : assigned
    Instrument o|--o{ History_Log : changes
    System_User o|--o{ History_Log : acts
```

每个实验室强制一个主管，每名主管至多负责一个实验室。每台仪器和每位技术员仅归属一个实验室。技术员与类别通过资质实现 M:N。预约用复合外键同时引用申请人和课题组，阻止不存在的组合，已分配后必须指定技术员。
