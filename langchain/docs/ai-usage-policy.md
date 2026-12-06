# AI tools usage policy (sample document)

## Approved access
Engineers use Claude and Gemini only through the company's Vertex AI project, via
LibreChat, Flowise or Claude Code configured for Vertex. Consumer chat apps are not approved
for company work.

## What must never be sent to a model
- Hardware schematics and PCB layouts
- Firmware source code from restricted repositories
- Customer data and credentials

## Cost controls
- Default to smaller models (Haiku, Flash) for summaries, titles and simple questions.
- The project has a monthly budget with alerts at 50%, 90% and 100%.
- Token usage is logged per call and reviewed weekly.

## Quota problems
A `429 RESOURCE_EXHAUSTED` error means a Vertex AI quota was hit. Check which quota is named
in the error (requests per minute, input tokens per minute or output tokens per minute), and
for which model and region, before requesting an increase.
