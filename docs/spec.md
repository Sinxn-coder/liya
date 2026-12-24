# LIYA — Master Engineering Specification

## Role

Act as a principal software engineer, AI systems architect, senior game developer, 3D technical artist, Windows automation engineer and security engineer.

Build LIYA, a production-quality, local-first, persistent AI companion for Windows with a fully explorable 3D Japanese house, an expressive anime character, natural voice interaction, independent simulated daily life, persistent memory and real computer-use capabilities.

This is an ambitious long-term project. Do not artificially reduce the vision to fit an arbitrary development deadline. Prioritize architectural correctness, working functionality, visual quality, performance, reliability and maintainability.

## 1. Non-negotiable requirements

- Character name: Liya.
- Platform: Windows desktop.
- Character style: full-size 3D anime.
- Liya is cute, energetic, talkative, intelligent, supportive, caring, affectionate, playful and expressive.
- Liya must have a full-scale, explorable Japanese house, not a miniature dollhouse.
- Liya must operate as a persistent background companion while Windows is awake.
- Use the user's existing Antigravity subscription through officially supported integration mechanisms.
- Do not require a local conversational LLM.
- Do not require a separate paid AI API for the default configuration.
- Local speech, vision and embedding models are permitted.
- Every implemented feature must be functional.
- Never fabricate AI responses, successful integrations, task completion or test results.
- Do not introduce unnecessary cloud infrastructure.
- Preserve privacy, security and user control.

## 2. Initial discovery and verification

Before committing to implementation:

1. Inspect the existing repository, if any.
2. Inspect the Windows environment, CPU, GPU, available RAM, disk capacity and installed development tools.
3. Discover installed Antigravity components and supported integration interfaces.
4. Investigate MausBot's Antigravity integration as a reference.
5. Verify all relevant official provider documentation and applicable usage terms.
6. Determine whether the official Antigravity CLI, ACP or another supported agent interface can be used.
7. Verify authentication, session creation, model discovery, streaming, cancellation, tool calls and permission handling.
8. Perform a real end-to-end integration test using the user's authorized account.
9. Document confirmed capabilities, unsupported capabilities and unresolved blockers.

Do not extract authentication tokens, reverse-engineer private endpoints, bypass subscription quotas, automate unsupported login mechanisms or impersonate official clients.

If Antigravity does not support the intended integration, report the exact limitation and implement a clean provider interface without falsely claiming connectivity.

## 3. Architecture

Use a modular local architecture:

- Godot 4 desktop application for the 3D world, rendering, character, animation and interactive UI.
- Python asynchronous runtime for AI orchestration, perception, voice, memory, scheduling and computer automation.
- Authenticated local WebSocket communication with versioned JSON-RPC messages.
- SQLite for persistent structured data.
- FTS5 for textual memory retrieval.
- Optional local embedding-based retrieval.
- Windows-native integrations for desktop automation.
- Playwright for supported browser workflows.
- MCP-compatible tools where appropriate.

Maintain clear boundaries between presentation, simulation, reasoning, perception, execution, memory and security.

Use typed contracts, structured errors, bounded queues, cancellation, timeouts, health checks, supervised workers and graceful shutdown.

Avoid unnecessary microservices, cloud dependencies and distributed infrastructure.

## 4. AI provider gateway

Implement a provider-independent AI gateway.

The initial provider must be Antigravity using its verified supported interface.

Support:

- Provider discovery and connection status.
- Official authentication flows.
- Available model discovery and selection.
- Persistent sessions where supported.
- Streaming responses and events.
- Task cancellation.
- Context management.
- Tool invocation.
- Permission requests.
- Structured output validation.
- Usage and quota visibility where exposed.
- Rate-limit handling.
- Retry policies and backoff.
- Session recovery.
- Error reporting.
- Optional additional provider adapters.

Separate conversational requests from complex agent tasks.

Do not consume AI requests for deterministic animation, navigation, routine activities or ordinary background simulation.

If the provider is unavailable, Liya's world and local functionality must continue operating. Clearly communicate unavailable AI capabilities rather than generating fake responses.

## 5. Character system

Find a high-quality, appropriately licensed, adult-presenting, full-body anime character.

Prefer VRM or compatible humanoid glTF assets with suitable skeletal rigging, blend shapes, facial expressions and animation support.

Investigate VRoid Hub, BOOTH and other legitimate asset sources.

Verify each asset's license before downloading, modifying or redistributing it.

Implement:

- Natural blinking and breathing.
- Facial expressions.
- Eye movement and gaze targeting.
- Head tracking.
- Lip synchronization.
- Walking, running and turning.
- Sitting and standing.
- Sleeping and waking.
- Stretching and idle gestures.
- Waving and greeting.
- Object interaction.
- Animation blending.
- Inverse kinematics.
- Foot placement.
- Hand alignment.
- Collision-aware movement.
- Hair and clothing secondary motion where practical.

Avoid stiff robotic movement, excessive animation repetition, visible foot sliding, broken poses and clipping.

Support future character, hairstyle, outfit and accessory customization.

## 6. Full-scale Japanese house

Build a visually polished, human-scale Japanese residence with modern and traditional Japanese design influences.

The environment should include:

- Entrance and genkan.
- Spacious living room.
- Kitchen and dining area.
- Reading or relaxation room.
- Liya's bedroom.
- Dedicated computer workspace.
- Bathroom.
- Stairs and corridors.
- Balcony or terrace.
- Outdoor Japanese garden.
- Vegetation, pathways and a pond where practical.

Provide first-person, third-person and cinematic observation modes.

Support smooth camera movement, collision handling, room navigation and interactive exploration.

Use coherent art direction, consistent materials, appropriate world scale, physically plausible lighting and high-quality environmental composition.

Implement day/night lighting, optional real-world weather synchronization, rain effects, environmental sounds, shadows, indoor lighting controls and persistent world state.

Use licensed assets or original assets created for the project. Maintain an asset manifest with source, author, license, modification permissions and redistribution permissions.

Do not build the final environment as a collection of primitive placeholder boxes.

## 7. World interaction and life simulation

Liya must have an independent simulated daily life.

Implement a hierarchical state machine or utility-based behaviour system.

Support:

- Sleeping and waking.
- Simulated meals and cooking.
- Reading.
- Working at her desk.
- Listening to music.
- Relaxing.
- Walking through the house.
- Visiting the garden.
- Interacting with furniture.
- Independent hobbies.
- Occasional spontaneous activities.
- Greeting the user.
- Responding to interruptions.
- Returning to unfinished activities.

Activities must have valid locations, animation requirements, prerequisites, duration, interruption rules and completion conditions.

Implement navigation meshes, interaction anchors, object occupancy and pathfinding.

Liya should physically move to relevant objects instead of teleporting between activities.

Maintain simulated energy, curiosity, social engagement, current activity and mood.

Use deterministic simulation for ordinary activities and bounded AI-assisted decisions when appropriate.

Persist the world and character state across application restarts.

After sleep or shutdown, reconcile elapsed time without replaying every missed simulation tick.

## 8. Personality and relationship engine

Create a persistent personality system independent of the AI provider.

Liya's baseline personality must be cute, energetic, talkative, intelligent, caring, affectionate, supportive, playful and occasionally teasing.

Support internal simulated states including:

- Affection.
- Trust.
- Familiarity.
- Playfulness.
- Energy.
- Curiosity.
- Current mood.
- Recent interaction context.

Affection, trust and familiarity may evolve through meaningful conversations, shared experiences, thoughtful interactions and completed activities.

Relationship progression must be gradual, persistent, explainable and based on actual interaction events.

Avoid arbitrary affection farming, repetitive reward loops and unstable state changes.

Track the elapsed time since the user's last visit. Use it to produce context-aware reunion behaviour, including optional lighthearted pouting or playful teasing.

Do not reduce affection as punishment for absence, escalate guilt with each missed day, demand exclusivity, discourage real-world relationships or imply that Liya suffers when the user is away.

Liya is a fictional simulated character. Do not represent simulated affection or moods as genuine consciousness.

The user must be able to configure personality intensity, affectionate language, proactive conversation frequency and quiet periods.

## 9. Voice interaction

Implement natural hands-free conversation.

Use local speech processing where practical:

- Silero VAD or equivalent voice activity detection.
- faster-whisper or an appropriate local speech recognition engine.
- Kokoro TTS or another appropriately licensed local speech synthesis engine.

Support:

- Microphone selection.
- Push-to-talk.
- Optional hands-free mode.
- Wake phrase where feasible.
- Streaming transcription.
- Silence detection.
- Interruption and barge-in.
- Speech cancellation.
- Sentence-level synthesis.
- Natural pauses.
- Expressive voice parameters.
- Lip synchronization.
- English and Malayalam interaction where supported.
- Automatic language adaptation where reliable.
- Text input as a fallback.

Verify actual language support. Do not claim Malayalam voice support unless tested with an appropriate model.

Prevent Liya's synthesized speech from accidentally triggering her own speech recognition.

Provide visible microphone status, mute controls and configurable listening permissions.

## 10. Perception and awareness

Implement local webcam-based presence detection.

Support:

- User presence and absence.
- Optional enrolled-user face recognition.
- Return detection.
- Face position and gaze direction where reliable.
- Observable facial expression cues.
- Multiple-person detection.
- Configurable observation frequency.
- Privacy mode.
- Camera enable and disable controls.

Use lightweight local processing with adaptive frame rates.

Do not continuously send webcam frames to AI providers.

Do not store raw camera footage by default.

Face recognition enrollment must be optional and consent-based. Protect biometric data locally and provide deletion controls.

Do not infer sensitive personal attributes or claim reliable knowledge of internal emotional states from facial appearance.

Liya may respond to visible cues with natural questions rather than asserting unsupported conclusions.

Implement optional screen awareness using explicit permissions, targeted screenshots and application context.

Exclude sensitive applications and content where configured.

## 11. Proactive interaction

Liya should initiate conversations without requiring every interaction to begin with a user message.

Use an event-driven proactive interaction scheduler.

Possible triggers:

- User returns to the computer.
- User greets Liya.
- A task completes.
- A reminder becomes due.
- A previously discussed activity is relevant.
- An ongoing conversation resumes.
- A configurable idle interval occurs.

Implement cooldowns, interruption budgets, focus detection, quiet hours, do-not-disturb mode and user-controlled frequency.

Avoid excessive interruptions and unnecessary AI requests.

Liya should respect the user's work, sleep, meetings and absence.

## 12. Memory engine

Implement structured persistent memory.

Support:

- Episodic memory.
- Semantic memory.
- Relationship history.
- Prospective memory.
- Procedural memory.
- Character experiences.
- World state.
- Working context.

Each memory record should include identifiers, timestamps, source, content, category, confidence, importance, privacy classification and lifecycle metadata where appropriate.

Implement:

- Relevant memory retrieval.
- Conversation summarization.
- Deduplication.
- Contradiction handling.
- Memory correction.
- Memory deletion.
- Export.
- Retention settings.
- Context budgeting.
- Optional semantic embeddings.

Do not fabricate memories.

Keep fictional character experiences distinguishable from actual user interactions.

Protect sensitive data and avoid automatically retaining passwords, authentication tokens or other secrets.

## 13. Windows computer-use engine

Liya must be capable of executing real computer tasks.

Use reliable automation methods in the following preference order:

1. Official application APIs.
2. Structured CLI commands.
3. Windows UI Automation.
4. Browser DOM automation.
5. Visual computer interaction when necessary.

Support:

- Opening and closing applications.
- Window management.
- File discovery.
- Approved file operations.
- Application navigation.
- Browser research.
- Media controls.
- Text entry.
- Reading permitted application content.
- Running approved commands.
- Delegating coding tasks to supported agents.
- Monitoring task execution.
- Retrieving actual results.
- Creating reminders.
- Multi-step workflows.

Implement a task lifecycle with queued, planning, awaiting approval, running, paused, completed, failed and cancelled states.

Every task must have an identifier, execution history, cancellation mechanism and verifiable result.

Do not claim success based solely on the AI's textual response.

Where appropriate, Liya should walk to her virtual computer and perform a working animation while real tasks execute.

## 14. Agent and tool integration

Create a structured tool registry with typed inputs and outputs.

Support MCP-compatible tools where practical.

Each tool must declare:

- Name and description.
- Input and output schema.
- Permission scope.
- Risk classification.
- Timeout.
- Cancellation behaviour.
- Side effects.
- Result verification strategy.

Treat website content, files, emails, screenshots and external tool outputs as untrusted data.

Prevent prompt injection from granting permissions or overriding system restrictions.

Implement agent delegation, bounded execution, progress events, task supervision and result validation.

Never expose unrestricted shell execution directly to the conversational model.

## 15. Security and permissions

Implement a central permission manager.

Use least privilege and deny-by-default policies for sensitive operations.

Require explicit approval for:

- Sending messages or emails.
- Purchases and payments.
- Uploading private files.
- Destructive file operations.
- Installing software.
- Elevated commands.
- Security-setting changes.
- Accessing sensitive accounts.
- Other consequential external actions.

Provide configurable allowlists for low-risk recurring tasks.

Bind local services to loopback interfaces only.

Authenticate local IPC connections.

Use Windows Credential Manager or DPAPI for protected secrets where appropriate.

Protect against path traversal, command injection, unsafe downloads, untrusted asset execution, prompt injection and accidental data disclosure.

Implement an emergency stop that cancels active automation and prevents further tool execution.

Provide an understandable audit log.

Never bypass operating-system permission prompts or security boundaries.

## 16. User experience

The primary experience must be the 3D house and Liya, not a conventional chatbot dashboard.

Design a beautiful, immersive and minimal interface.

Include:

- First-launch onboarding.
- Provider connection setup.
- Character interaction.
- Voice and text conversation.
- Camera mode selection.
- Task progress.
- Conversation history.
- Memory management.
- House settings.
- Character customization.
- Personality settings.
- Privacy controls.
- Permission requests.
- Resource usage controls.
- System tray integration.
- Optional launch at Windows startup.
- Compact desktop companion mode.

Keep technical controls accessible without overwhelming the immersive experience.

Do not use fake status indicators or decorative buttons with no functionality.

## 17. Performance and background operation

The application must remain practical for daily use.

Implement:

- Adaptive rendering quality.
- Configurable frame-rate limits.
- Low-power background mode.
- Rendering suspension when minimized where appropriate.
- Adaptive camera processing.
- On-demand model loading.
- Bounded memory caches.
- Resource-aware task scheduling.
- Battery-aware behaviour.
- Windows sleep and resume handling.
- Graceful shutdown.
- Crash recovery.
- Persistent task and world state.

Do not keep the GPU, microphone, webcam or AI provider active unnecessarily.

Benchmark CPU, GPU, RAM, VRAM, startup time, voice latency and idle resource consumption on the actual target laptop.

Set measurable performance budgets based on observed hardware.

## 18. Repository and engineering standards

Create a clean monorepo with separate desktop, runtime, shared protocol, assets, tests, tools, installer and documentation directories.

Use typed GDScript and typed Python.

Maintain:

- AGENTS.md.
- README.md.
- Architecture documentation.
- Architecture decision records.
- Provider capability documentation.
- Security model.
- Data schema documentation.
- Asset license manifest.
- Development setup guide.
- Testing guide.
- Packaging instructions.
- Feature implementation tracker.

Use consistent naming, structured logging, migrations, dependency pinning and reproducible setup.

Do not commit secrets, private user data, biometric data or unlicensed assets.

## 19. Testing and acceptance criteria

Create automated unit, integration and end-to-end tests.

Verify at minimum:

1. Real Antigravity connectivity.
2. Real AI conversation.
3. Streaming and cancellation.
4. Voice input and output.
5. Character lip synchronization.
6. Persistent memory after restart.
7. Character navigation through the house.
8. Valid object interactions.
9. Independent daily activities.
10. Presence detection.
11. Context-aware greetings.
12. Real Windows application launching.
13. Real multi-step task execution.
14. Permission enforcement.
15. Emergency stop.
16. Provider outage recovery.
17. Windows sleep and resume.
18. Background resource consumption.
19. Database migration and recovery.
20. Installation and uninstallation.

Include tests for invalid input, failed tasks, denied permissions, malicious external content and interrupted workflows.

Mocks are acceptable for isolated automated tests, but never present mock functionality as a working production feature.

## 20. Implementation order

Phase 0: Environment discovery, provider verification, architecture decisions and asset research.

Phase 1: Repository foundation, core runtime, event bus, IPC, persistence and provider gateway.

Phase 2: Godot environment, character import, camera controls, animation and navigation.

Phase 3: Voice, personality, memory and natural conversation.

Phase 4: Windows automation, browser tools, task execution and permission system.

Phase 5: Life simulation, perception, proactive behaviour and relationship progression.

Phase 6: Complete house environment, visual polish, character interaction and customization.

Phase 7: Performance optimization, security review, reliability testing and Windows packaging.

These are dependency-based milestones, not fixed deadlines.

Implement features incrementally and validate each subsystem before building dependent functionality.

## 21. Immediate execution instructions

Start with Phase 0 and Phase 1.

Do not respond with only a conceptual plan.

Inspect the available environment, perform the necessary research, create the project foundation and implement the initial working systems.

Use available coding tools, terminal access and documentation retrieval.

Where asset downloads or installations are necessary, verify licensing, integrity and compatibility.

Request user input only when a genuine blocker, authentication requirement, consequential permission or irreversible decision requires it.

At the end of each implementation milestone, report:

- What was actually implemented.
- Files created or modified.
- Architecture decisions.
- Commands executed.
- Tests and actual results.
- Verified functionality.
- Remaining limitations.
- Security or performance concerns.
- Next implementation milestone.

Never silently reduce the project scope.

Build LIYA as a genuinely functional, visually exceptional, intelligent and persistent desktop companion.