Executive Summary
This report presents an end-to-end AI project design using TensorFlow, covering problem formulation, data strategy, model development, evaluation, deployment, ethical considerations, and operationalization. The case study focuses on predicting 30-day hospital readmissions, emphasizing fairness, compliance (HIPAA), and reliable performance.

PART 1: SHORT ANSWER QUESTIONS (30 points)

1. Problem Definition
Hypothetical Problem: Predicting student dropout risk in the next academic term.
Objectives:
- Detect at-risk students early to trigger timely academic and advising interventions.
- Personalize support recommendations (tutoring, financial counseling, course load adjustments).
- Improve term-to-term retention and long-term graduation rates.
Stakeholders: University administration and academic advisors; students and their guardians.
KPI: F1-score for dropout vs persistence (target ≥ 0.90) to balance precision and recall for finite intervention resources.

2. Data Collection & Preprocessing
Data Sources:
- Student Information System (SIS): GPA, credits, withdrawals, major changes, attendance.
- LMS Logs: logins, time-on-platform, assignment submissions, quiz performance.
Potential Bias: Socioeconomic underrepresentation (e.g., fewer digital engagement signals in low-resource settings) may lead to underestimation of risk for disadvantaged groups.
Preprocessing:
- Missing data: median imputation for numeric features; “Unknown” for categorical; add missingness indicators for informative fields.
- Normalization: z-score or robust scaling for skewed features (e.g., engagement counts).
- Encoding: one-hot for low-cardinality categories (cohort, major), frequency/target encoding for high-cardinality codes (courses); aggregate temporal activity windows (7/30/90 days).

3. Model Development
Model: TensorFlow Keras Sequential (MLP). Rationale: captures non-linear interactions between academic and engagement features; integrates with tf.data, TFX, and TF Serving.
Data Split: 70% train, 15% validation, 15% test; time-aware split by term to avoid leakage (train on earlier terms).
Hyperparameters:
- Learning rate (optimizer): governs convergence stability and generalization.
- Network capacity (hidden layers/units, e.g., [128, 64]): balances under/overfitting; regularize with dropout/L2.

4. Evaluation & Deployment
Metrics:
- Precision: ensures flagged students genuinely need intervention (resource efficiency).
- Recall: ensures the system captures most at-risk students (impact on retention).
Concept Drift: Temporal changes in feature distributions or feature–label relationships (e.g., policy changes). Monitoring: rolling precision/recall/F1, feature drift using PSI/KS, calibration checks; retraining triggers via drift thresholds using TFDV/TFMA.
Deployment Challenge: Scalability and latency for daily scoring. Mitigation: feature store with batch + incremental updates, tf.data pipelines, TensorFlow Serving behind autoscaling and an API gateway.

Student Risk Scoring Pipeline (ASCII)

  +-------------------+        +---------------------------+        +-------------------+        +--------------------+
  |  SIS & LMS Data   |  ETL   | Feature Store (daily/RT) |  Read  |  TF SavedModel    |  Serve |  Advisors Dashboard |
  | (GPA, logs, etc.) | -----> |  (aggregates, encodings) | -----> | (Keras Sequential)| -----> | (scores + explain)  |
  +-------------------+        +---------------------------+        +-------------------+        +--------------------+
                                      ^                                         |
                                      |   Retrain trigger (drift/perf)          v
                                  +-----------+                           +----------------+
                                  |  TFDV/TFMA| <------------------------- | Monitoring/ALM |
                                  +-----------+                           +----------------+

PART 2: CASE STUDY APPLICATION (40 points)

1. Problem Scope
Problem: Predict probability of 30‑day readmission at discharge.
Objectives: Reduce avoidable readmissions via targeted transitional care; improve outcomes and quality metrics; allocate care management resources efficiently.
Stakeholders: Patients/caregivers; clinicians (hospitalists, nurses), care managers; hospital administration; IT/operations; compliance.

2. Data Strategy
Data Sources:
- EHR (FHIR/HL7): diagnoses (ICD‑10), procedures, medications, labs, vitals, allergies, discharge disposition, length of stay, discharge notes.
- Utilization: prior admissions/ED visits and recency.
- Demographics & SDOH: age, sex, insurance type, ZIP-based deprivation indices (where permitted).
Ethical Concerns:
- Patient Privacy: PHI protection, minimum necessary access, de-identification for model development.
- Bias: ZIP/insurance can proxy socioeconomic disparities; historical treatment differences may embed inequity.
Preprocessing Pipeline:
- Identity resolution and de-identification; strict role-based access and audit logging.
- Feature engineering: Charlson/Elixhauser indices, prior utilization counts (7/30/90/365 days), polypharmacy, abnormal labs, discharge disposition, high-risk medication flags.
- Missing data: clinically informed imputation (carry-forward recent values or median) plus missingness flags.
- Normalization: robust scaling for labs/vitals; winsorize extreme outliers.
- Encoding: one-hot for low-cardinality fields; frequency encoding for diagnosis groups; bag-of-codes aggregations.
- Splitting: by discharge date with patient-level separation between train/val/test.

3. Model Development
Model Choice: Logistic Regression (baseline) for interpretability and calibrated probability outputs; accepted in clinical governance and easy to audit. TensorFlow implementation via tf.keras (dense layer with sigmoid) or tf.estimator.LinearClassifier.
Hypothetical Confusion Matrix (N=300, threshold aligned with care capacity):
TP=80, FP=30, FN=20, TN=170
Precision = 80 / (80 + 30) = 0.73
Recall = 80 / (80 + 20) = 0.80
Validation:
- Time-based split (train: earlier discharges; val: next period; test: most recent).
- 5-fold cross-validation on contiguous time folds where feasible; threshold tuning for operational capacity; probability calibration (Platt/isotonic); slice-based evaluation with TFMA for subgroups (age, sex, race, insurance, SDOH).

Model Training/Validation Workflow (ASCII)

  +-------------------+      +----------------------+      +-------------------+      +--------------------+
  | Train Split (70%) | ---> |  Train (fit model)   | ---> | Validate (15%)    | ---> | Tune HP / EarlyStop |
  +-------------------+      +----------------------+      +-------------------+      +--------------------+
                                                                                             |
                                                                                             v
                                                                                     +---------------+
                                                                                     | Test (15%)    |
                                                                                     | AUROC/PR/Cal  |
                                                                                     +---------------+

4. Deployment
Integration Steps:
- Export SavedModel (model.save()); serve with TensorFlow Serving (REST/gRPC).
- Build a feature store fed by EHR/ADT (HL7/FHIR) with nightly batch + event-driven updates.
- Integrate into EHR as SMART on FHIR app/widget showing risk score and key contributors; capture clinician feedback for retraining.
- Monitoring: TFMA (performance and calibration), TFDV (schema and drift), latency/uptime SLOs, alerting on degradation.
Compliance (HIPAA):
- Encryption in transit (TLS 1.2+) and at rest (FIPS 140‑2 validated); least‑privilege IAM; PHI audit trails; BAAs with vendors; retention/disposal policies; versioning and model cards; bias testing reports.
Scalability & Performance:
- Autoscaling TF Serving replicas; batch scoring for scheduled discharges plus on-demand scoring on discharge events; caching computed features; VPC isolation, WAF, KMS/HSM for secrets.

Hospital Integration Architecture (ASCII)

  +------------+    HL7/FHIR    +-------------------+    features    +-------------------+    REST/gRPC    +------------------+
  |   EHR/ADT  |  ------------> |  Ingestion/ETL    |  ----------->  |  Feature Store    |  ----------->  | TF Serving (Model)|
  +------------+                 +-------------------+                +-------------------+                +------------------+
                                                                                                                  |
                                                                                                                  v
                                                                                                         +-------------------+
                                                                                                         | SMART on FHIR App |
                                                                                                         | (risk + explain)  |
                                                                                                         +-------------------+
                                                                                                                  |
                                                                                                                  v
                                                                                                         +-------------------+
                                                                                                         | Monitoring (TFMA, |
                                                                                                         |  TFDV, logs, SLO) |
                                                                                                         +-------------------+

5. Optimization
Overfitting Reduction: L2 regularization for Logistic Regression; if using a Keras MLP, add dropout (e.g., 0.2–0.5), early stopping, and L2 on dense layers; cross-validate thresholds.

PART 3: CRITICAL THINKING (20 points)

1. Ethics & Bias
Impact of Bias: Under-captured utilization/SDOH for underserved groups can produce lower predicted risk, reducing follow-up care and exacerbating disparities in outcomes.
Mitigation Strategy: Subgroup audits (precision/recall/calibration) with TFMA; reweight or resample underrepresented cohorts; constrain or regularize proxy features (ZIP, insurance); governance review with clinicians and ethics board; consider threshold adjustments by subgroup within policy.

2. Trade-offs
Interpretability vs Accuracy: Logistic Regression is transparent and audit-friendly but may miss complex interactions. Gradient boosting or neural networks can improve accuracy but require explainability tooling (e.g., SHAP, TF-DF feature attributions), stricter governance, and calibration checks.
Limited Compute: Prefer Logistic Regression or compact gradient-boosted models; precompute features; batch rather than real-time scoring; quantize/optimize models; keep serving stateless and lightweight.

PART 4: REFLECTION & WORKFLOW DIAGRAM (10 points)

1. Reflection
Most Challenging: Constructing a leakage-free, fair data pipeline across heterogeneous clinical sources while preserving PHI privacy and aligning thresholds with care team capacity.
Improvements with More Time/Resources: Multi-hospital dataset and external SDOH linkage; advanced NLP over discharge notes; prospective A/B pilots; automated TFX retraining with drift/bias gates; continuous calibration monitoring and clinician feedback loops.

2. Workflow Diagram (CRISP-DM)

CRISP-DM Workflow (ASCII)

  +-----------------------+     +-------------------+     +-------------------+     +------------------+
  | Business Understanding| --> | Data Collection   | --> | Preprocessing     | --> | Model Training   |
  +-----------------------+     +-------------------+     +-------------------+     +------------------+
                                                                             \
                                                                              \
                                                                               v
                                +------------------+     +------------------+     +------------------------+
                                | Evaluation       | --> | Deployment       | --> | Monitoring & Retraining|
                                +------------------+     +------------------+     +------------------------+

TensorFlow Implementation Notes (Concise)
- Data/Input: tf.data pipelines with caching/prefetch; schema consistency via tf.Transform (TFX).
- Modeling: tf.keras (Sequential/Functional); EarlyStopping, ReduceLROnPlateau; model.save() for SavedModel export.
- Evaluation: TFMA for slice-based metrics and calibration; threshold tuning on validation; confidence intervals via bootstrapping where needed.
- Drift/Schema: TFDV to compute statistics, detect drift, and enforce schema constraints.
- Serving: TensorFlow Serving with autoscaling; REST/gRPC endpoints gated by hospital SSO/OAuth; versioned rollouts and canary testing.


