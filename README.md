# MedDosingApp
Think like a pill organizer except easier and free.

## Healthcare.gov configuration

The app reads the Healthcare.gov API credential from `HEALTHCARE_GOV_API_KEY`.
For local development, add it to the Run scheme's environment variables. For an
archived app, provide the value through an uncommitted build configuration and
expose it as the `HEALTHCARE_GOV_API_KEY` Info.plist value. Do not commit API
credentials to source control.

Medication suggestions include ACA preventive medications and common non-$0
prescriptions, including ADHD medications. The shown price is a tier-based
estimate; pharmacy-specific pricing, deductible progress, and formulary rules
can change the final amount.

The live medication search uses publicly available RxNorm data from the U.S.
National Library of Medicine (NLM), National Institutes of Health, and the
Department of Health and Human Services. NLM is not responsible for the app and
does not endorse or recommend it.
