# Waingoo App Workflow Blueprint

## Overview

Waingoo is a shopping assistant backend that discovers products from Instagram posts, processes them with scoring algorithms, and returns the best matches. This blueprint outlines enhancements to support a user-facing chat service interface with n8n orchestration, session-based question flows, and improved payload handling.

## Current Architecture Assessment

### Existing Components

1. **NestJS Backend** (`waingoo-backend`)
   - Search API: `POST /search` - accepts product description, returns top 5 matches
   - Sources API: CRUD for Instagram sources
   - Discovery Service: Scrapes Instagram posts via Ensemble Data provider
   - Processing Pipeline: Scores, ranks, enriches product snapshots
   - Database: PostgreSQL with TypeORM entities

2. **Data Flow**

   ```
   User Request → SearchController → SearchService → InstagramDiscovery → Processing → Response
   ```

3. **Current Limitations**
   - Returns single image URL per product (should return all media URLs)
   - No callback/webhook support for async processing
   - No session management for multi-turn conversations
   - No integration with chat services (Telegram, WhatsApp)
   - No status polling endpoint

## Enhancement 1: Multiple Image URLs Fix

### Current State

- `IInstagramPost.mediaUrls: string[]` already captures multiple URLs
- `ProductSnapshotDto.imageUrls: string[]` defined as array
- **Issue**: Ensemble Data provider may only return first image

### Solution

1. Update `extractMediaUrls()` in `ensemble-data.provider.ts` to extract all images from carousel media
2. Ensure `InstagramDiscoveryService.normalizePost()` preserves all URLs
3. Verify response includes all image URLs in `SearchResponseDto`

### Implementation Steps

```typescript
// In ensemble-data.provider.ts - extractMediaUrls method
private extractMediaUrls(post: any): string[] {
  const urls: string[] = [];

  // Primary display URL
  if (post.display_url) {
    urls.push(post.display_url);
  }

  // Carousel media (multiple images)
  if (post.carousel_media && Array.isArray(post.carousel_media)) {
    post.carousel_media.forEach((media: any) => {
      if (media.display_url) {
        urls.push(media.display_url);
      }
      // Also check for video thumbnails if needed
      if (media.video_versions && media.video_versions[0]?.url) {
        urls.push(media.video_versions[0].url);
      }
    });
  }

  // Return unique URLs
  return [...new Set(urls)];
}
```

## Enhancement 2: n8n Integration Workflow

### Architecture Design

```
┌─────────────────┐    ┌──────────────┐    ┌─────────────────┐
│  Chat Service   │───▶│     n8n      │───▶│  Waingoo Backend│
│  (OpenClaw)     │◀───│  Workflow    │◀───│                 │
└─────────────────┘    └──────────────┘    └─────────────────┘
       │                       │                       │
       │                       │                       │
┌──────▼────────────┐  ┌──────▼────────────┐  ┌──────▼────────────┐
│   User Session    │  │  Question Flow    │  │  Product Search   │
│   Management      │  │  Orchestration    │  │  & Processing     │
└───────────────────┘  └───────────────────┘  └───────────────────┘
```

### n8n Workflow Components

1. **Webhook Trigger**: Receive messages from chat service (Telegram/WhatsApp)
2. **Session Management**: Create/retrieve user session based on chat ID
3. **Question Flow Engine**: Guide user through 5-7 questions
4. **Payload Builder**: Construct search request from session data
5. **API Call**: Invoke Waingoo `/search` endpoint
6. **Response Formatter**: Format results for chat display
7. **Callback/Webhook**: Send results back to chat service
8. **Status Polling**: Provide `/status/{sessionId}` endpoint for missed callbacks

### n8n Node Configuration

```json
{
  "workflow": {
    "nodes": [
      {
        "name": "Telegram Webhook",
        "type": "n8n-nodes-base.telegramTrigger"
      },
      {
        "name": "Session Lookup",
        "type": "n8n-nodes-base.function",
        "properties": {
          "jsCode": "// Retrieve or create session"
        }
      },
      {
        "name": "Question Router",
        "type": "n8n-nodes-base.if",
        "properties": {
          "conditions": [
            {
              "leftValue": "{{$node[\"Session Lookup\"].json.session.step}}",
              "rightValue": "0"
            }
          ]
        }
      },
      {
        "name": "Call Waingoo API",
        "type": "n8n-nodes-base.httpRequest",
        "properties": {
          "method": "POST",
          "url": "https://waingoo-api.example.com/search",
          "authentication": "genericCredentialType",
          "sendBody": true
        }
      }
    ]
  }
}
```

## Enhancement 3: Session-Based Question Flow

### Question Design (5-7 Questions)

1. **Product Category**: "What type of product are you looking for?" (electronics, furniture, clothing, etc.)
2. **Specific Item**: "Can you describe the item in more detail?" (brand, model, specifications)
3. **Condition Preference**: "New, used, or refurbished?"
4. **Price Range**: "What's your budget range?" (min/max)
5. **Location Preference**: "Any preferred seller location?" (city, neighborhood)
6. **Urgency**: "How soon do you need this?" (immediate, this week, flexible)
7. **Additional Details**: "Any other important features or requirements?"

### Session Data Structure

```typescript
interface UserSession {
  sessionId: string;
  chatId: string;
  channel: "telegram" | "whatsapp";
  currentStep: number;
  completedSteps: number;
  answers: {
    category?: string;
    description?: string;
    condition?: "new" | "used" | "refurbished" | "any";
    minPrice?: number;
    maxPrice?: number;
    location?: string;
    urgency?: "immediate" | "this_week" | "flexible";
    additionalDetails?: string;
  };
  searchResultId?: string;
  status: "active" | "completed" | "failed";
  createdAt: Date;
  updatedAt: Date;
}
```

### LLM Guidance Document (`/docs/llm-question-flow.md`)

Create a markdown guide for the chat service LLM to:

- Understand the 5-7 question sequence
- Extract structured data from user responses
- Handle edge cases (vague answers, changing requirements)
- Build the final search payload

## Enhancement 4: Status Endpoint for Polling

### New API Endpoints

1. **`POST /sessions`**: Create new session
2. **`GET /sessions/:sessionId`**: Get session status and results
3. **`GET /sessions/:sessionId/status`**: Lightweight status check
4. **`POST /sessions/:sessionId/callback`**: Receive callback from n8n

### Implementation

```typescript
// In search.controller.ts - add new endpoints
@Post('sessions')
async createSession(@Body() dto: CreateSessionDto): Promise<SessionResponseDto> {
  return this.searchService.createSession(dto);
}

@Get('sessions/:sessionId/status')
async getSessionStatus(@Param('sessionId') sessionId: string): Promise<SessionStatusDto> {
  return this.searchService.getSessionStatus(sessionId);
}
```

## Enhancement 5: OpenClaw Model Configuration Update

### Current Configuration

- Primary: `openrouter/deepseek/deepseek-v3.2-exp`
- Fallbacks: Gemini 2.5, Claude Sonnet 3.5, Claude Opus 4.1

### Add Gemini 3.1 Pro

Update `~/.openclaw/openclaw.json`:

```json
"model": {
  "primary": "openrouter/deepseek/deepseek-v3.2-exp",
  "fallbacks": [
    "openrouter/google/gemini-2.5-flash",
    "openrouter/google/gemini-3.1-pro-exp",  // New addition
    "openrouter/anthropic/claude-3.5-sonnet",
    "openrouter/anthropic/claude-opus-4.1"
  ]
}
```

### Directive for Clawd Bot

```bash
# Directive to work on waingoo app
openclaw agent --message "Work on waingoo app enhancements: 1) Fix image URLs to return all media, 2) Implement session management, 3) Create n8n workflow integration, 4) Add status polling endpoint. Use model openrouter/deepseek/deepseek-v3.2-exp for this task."
```

## Implementation Roadmap

### Phase 1: Immediate Fixes (Week 1)

1. Update Ensemble Data provider to extract all image URLs
2. Verify response includes multiple images
3. Add Gemini 3.1 Pro to OpenClaw config

### Phase 2: Session Management (Week 2)

1. Design session database schema
2. Implement session CRUD endpoints
3. Create question flow logic

### Phase 3: n8n Integration (Week 3)

1. Set up n8n instance
2. Create webhook workflows
3. Implement API integration with Waingoo

### Phase 4: Chat Service Integration (Week 4)

1. Configure OpenClaw Telegram/WhatsApp channels
2. Create LLM guidance document
3. Test end-to-end flow

### Phase 5: Monitoring & Optimization (Week 5)

1. Add status polling endpoint
2. Implement error handling
3. Performance testing

## Success Metrics

- Multiple image URLs returned for 100% of carousel posts
- Session completion rate > 80%
- Average time to first result < 30 seconds
- Callback success rate > 95%
- Status endpoint availability 99.9%

## Next Steps

1. Review this blueprint with stakeholders
2. Prioritize Phase 1 implementation
3. Set up development environment
4. Begin coding with test-driven approach
