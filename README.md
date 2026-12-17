# Hospital Data Transformation 

This project demonstrates a private, event-driven data pipeline on AWS that ingests hospital data from HL7 messages and batch files, removes patient identities, and turns the cleaned data into simple metrics such as visits per hospital. This makes reports timelier and reduces manual data entry for hospitals.

The architecture runs in a private network with no internet route. HL7 v2 messages arrive over TCP 2575 (MLLP) and are saved untouched to S3, then AWS Step Functions and Lambda parse and de-identify each one, while an AWS Glue job handles batch files. Lake Formation hides the patient hash from reporting, and Terraform builds it all with a backup copy in a second region. The HL7 listener runs as a local copy in the lab, because the load balancer for the container version is private and only reachable through a VPN or Direct Connect.

## What it does

1. Hospital messages and files come in.
2. The original is saved untouched, so nothing is lost.
3. Names, birth dates and addresses are removed, and IDs are scrambled, so nobody can tell who a patient is.
4. The cleaned data can be queried and turned into simple numbers, such as visits per hospital and average length of stay.

## Why we built it this way

- **Private by default.** The system has no route to the public internet, because health data is sensitive.
- **Keep the original.** Every message is saved exactly as it arrived. If something breaks or the rules change, we can run it again.
- **Remove identity early.** Analysis only ever sees cleaned data, and some columns are hidden even from the reporting tool.
- **Never delete.** Old data moves to cheaper storage instead of being removed.
- **Everything as code.** The whole setup is written in Terraform, so it can be rebuilt the same way every time.
- **Kept simple on purpose.** We left out heavier AWS services because they would add cost without helping a small project.

## The data

No real patient data is used.

- **Hospital messages.** These come from Open Sim Hospital, a public simulated hospital dataset that follows UK NHS conventions. It was the easiest realistic source we could get access to. Instead of connecting the pipeline to it directly, we download a sample as files and feed those in. That also keeps the private network closed.
- **Batch files.** These come from Synthea, a free tool that generates fake patients.
- **A caveat.** Because the messages follow UK conventions, they are not a perfect match for Canadian hospitals.

## Backups

The primary region is ca-central-1 (Montreal) and the backup region is ca-west-1 (Calgary), so everything stays in Canada. Data and backups from the primary region are copied to the backup region.

For additional backups and more resilience, the data could also be moved to another cloud.

## Known limitations

- Removing identity is basic and has not been reviewed by a privacy expert. 
- It handles the common parts of hospital messages. Real hospital messages vary a lot.
- It is built for small volumes. Many tiny files would need tidying up at scale.
- The clean-up switches (force destroy on, deletion protection off) are there so the project is easy to tear down. A real system should turn them back on.
- Some parts cost money while they run, mainly the private network connections and the load balancer. A budget alert and an on and off switch help keep that in check.

## Ideas for the future

- Connect Snowflake, most simply by exporting its data into the pipeline as files.
- Use more realistic Canadian data and public Canadian hospital statistics for comparison.
- Stronger privacy checks, including reading free-text notes.
- Cheaper and faster queries by tidying up the small files.
- A sturdier and more secure HL7 receiver.
- A recovery drill, and separate AWS accounts for development and production.
- Support for newer standards such as FHIR.
- A copy in another cloud, if the transfer cost is acceptable.
- **A public intake area for public data.** Add a separate, locked-down entry point on the open internet that automatically collects openly published information, such as public hospital datasets, checks it, and then hands it over to the private network. This would replace the manual download of the NHS-style data. Only public, non-sensitive data would go this way, and real patient data would keep using private connections.

### More we could learn from the data we already have

This project only uses admission messages.

**From admissions and encounters, which we already collect**

- **True visit counts.** Join the admit, transfer and discharge messages for each stay, so every visit is counted once instead of once per message.
- **Length of stay in more detail.** The middle value and the spread, not just the average, by hospital and patient type.
- **Trends and busy times.** Visits by day, week and month, and by day of the week.
- **Common diagnoses.** The most frequent diagnosis codes at each hospital, grouped into broad categories.
- **Readmissions.** Because each patient ID is scrambled the same way every time, we could see who returns within 30 days without knowing who they are. This needs a separate, tightly controlled step, because the reporting tool is not allowed to see the patient hash.
- **Age and sex groups.** Turn birth dates into age bands before they are dropped, so we can report by group without keeping the date.

**Other information in this data**

- **Lab activity.** Counts of lab results by test type, and how long results take if the messages carry the times. Counts only, never the results themselves.
- **Orders, medications and vaccinations.** Volumes from general orders, pharmacy orders and immunization messages.
- **Clinical documents.** How many are filed, and how quickly after a visit.

**From the other Synthea files**

- **Conditions, medications, procedures and immunizations.** The same batch export includes these files, which would show which conditions and treatments are most common.
- **Hospital names and regions.** A small reference table that turns facility codes into readable hospital names.

Each of these keeps a little more detail than we keep today, so each one needs a privacy check first, and very small counts should be hidden so they cannot point to one person.

