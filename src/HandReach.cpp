// Things are used by the hand that touches them.
//
// The game picks what the player can use with a line from the eyes: each update it starts a trace, and what the trace finds is
// put into the interaction component as a candidate. The next update checks the candidate (can it be used, by this player, now)
// and makes it the target: the prompt, the outline and the Interact button all belong to the target. Here the candidate is
// what a hand touches instead. All of the game's own checks stay.
//
// In some places the engine needs 9 ms for one search around a hand (it goes through a long list of collision objects before it looks at
// their kind; 2026-12-29), and that 40 times a second. There the search is made without the collision world: Things keeps the usable things
// nearby, found by going through the list of all objects a piece at a time.
//
// stalker2/hand_interact.lua sends where the hands are, and hears which hand has a target once the game has taken it.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <string>
#include <unordered_map>
#include <vector>

#include <windows.h>
#include "uevr/API.hpp"
#include "HandReach.hpp"
#include "utility/Module.hpp"
#include "utility/Scan.hpp"

using namespace uevr;

namespace hand_reach {
namespace {
    // The player's interaction component. The pattern in hook() holds the last three.
    constexpr size_t TARGET = 0xB0;           // weak pointer: the actor in use
    constexpr size_t EYE_TRACE = 0xF8;        // the trace from the eyes that is under way; an answer to another one is thrown away
    constexpr size_t BACK_TRACE = 0x100;      // the same, from the thing back to the eyes
    constexpr size_t CANDIDATE = 0x168;       // two weak pointers: actor, part of it; then an array that stays empty
    constexpr size_t CANDIDATE_ARRAY = 0x178;
    constexpr size_t CANDIDATE_SET = 0x188;
    constexpr size_t LOST = 0x190;            // nothing was found: let go of the target
    constexpr uint8_t INTERACTIVE = 15;       // the game's trace channel for things that can be used
    constexpr uint8_t BLOCKS = 2;
    constexpr uint64_t SEARCH_MS = 50, STALE_MS = 300, FORGET_MS = 5000;
    constexpr double SLOW_MS = 1.5, NEARBY_CM = 800.0, PART_CM = 400.0;
    constexpr uint64_t SLOW_FOR_MS = 30000;   // then the engine's search is tried once more
    constexpr int32_t A_PIECE = 3000;         // objects looked at in one update
    constexpr double STAY_CM = 3.0;           // so much nearer must another thing be to take over

    struct Vec { double x, y, z; };
    struct Weak {
        int32_t index, serial;
        bool operator==(const Weak&) const = default;
        explicit operator bool() const { return serial != 0; }
    };
    struct Hand { API::UObject* controller{}; int32_t index{}; bool there{}; Vec at{}; };
    struct Found { API::UObject* actor{}; Weak what{}, part{}; int hand{-1}; bool item{}; double score{1e9}; };

    using update_t = void(void* self);
    update_t* g_original{};
    Hand g_hands[2]{};
    double g_reach{};
    bool g_eyes{true};
    uint64_t g_hands_at{}, g_searched_at{}, g_updated_at{};
    Found g_found{};
    std::string g_told{"none"};

    // One of the engine's own functions, its parameters found by name.
    struct Call {
        API::UFunction* function{};
        API::UObject* object{};
        bool good{};
        alignas(16) uint8_t params[0x800]{};

        Call(API::UClass* owner, const wchar_t* name, bool is_static) {
            if(owner == nullptr) return;
            function = owner->find_function(name);
            object = is_static ? owner->get_class_default_object() : nullptr;
            good = function != nullptr && (!is_static || object != nullptr) && function->get_properties_size() > 0 && function->get_properties_size() <= (int)sizeof(params);
        }
        int at(const wchar_t* name) {
            const auto p = good ? function->find_property(name) : nullptr;
            if(p == nullptr) { good = false; return 0; }
            return p->get_offset();
        }
        void clear() { std::memset(params, 0, sizeof(params)); }
        template <typename T> T& get(int offset) { return *(T*)(params + offset); }
        void run(API::UObject* on = nullptr) { (on != nullptr ? on : object)->process_event(function, params); }
    };

    API::UClass* a_class(const wchar_t* name) { return API::get()->find_uobject<API::UClass>(name); }

    struct Engine {
        API::UClass* primitive = a_class(L"Class /Script/Engine.PrimitiveComponent");
        API::UClass* scene = a_class(L"Class /Script/Engine.SceneComponent");
        API::UClass* interaction = a_class(L"Class /Script/Stalker2.InteractionComponent");
        API::UClass* item = a_class(L"Class /Script/Stalker2.UIDActor_ItemContainer");

        Call overlap{a_class(L"Class /Script/Engine.KismetSystemLibrary"), L"SphereOverlapComponents", true};
        int o_world = overlap.at(L"WorldContextObject"), o_at = overlap.at(L"SpherePos"), o_radius = overlap.at(L"SphereRadius"), o_types = overlap.at(L"ObjectTypes"),
            o_class = overlap.at(L"ComponentClassFilter"), o_ignore = overlap.at(L"ActorsToIgnore"), o_out = overlap.at(L"OutComponents");

        Call response{primitive, L"GetCollisionResponseToChannel", false};
        int r_channel = response.at(L"Channel"), r_result = response.at(L"ReturnValue");

        Call closest{primitive, L"GetClosestPointOnCollision", false};
        int c_point = closest.at(L"Point"), c_result = closest.at(L"ReturnValue");

        Call place{scene, L"K2_GetComponentLocation", false};
        int p_result = place.at(L"ReturnValue");

        Call owner{a_class(L"Class /Script/Engine.ActorComponent"), L"GetOwner", false};
        int w_result = owner.at(L"ReturnValue");

        Call component{a_class(L"Class /Script/Engine.Actor"), L"GetComponentByClass", false};
        int g_class = component.at(L"ComponentClass"), g_result = component.at(L"ReturnValue");

        // Only for the search without the collision world.
        Call parts{a_class(L"Class /Script/Engine.Actor"), L"K2_GetComponentsByClass", false};
        int l_class = parts.at(L"ComponentClass"), l_result = parts.at(L"ReturnValue");

        Call stands{a_class(L"Class /Script/Engine.Actor"), L"K2_GetActorLocation", false};
        int s_result = stands.at(L"ReturnValue");

        // Only for the weak pointers in what it returns: Unreal has no function that gives them out alone.
        Call hit{a_class(L"Class /Script/Engine.GameplayStatics"), L"MakeHitResult", true};
        int h_actor = hit.at(L"HitActor"), h_part = hit.at(L"HitComponent"), h_item = hit.at(L"HitItem"), h_weak_actor = 0, h_weak_part = 0;

        bool good = false;

        Engine() {
            const auto result = hit.at(L"ReturnValue");
            if(!hit.good || !overlap.good || !response.good || !closest.good || !place.good || !owner.good || !component.good || interaction == nullptr || item == nullptr) return;
            const auto layout = ((API::FStructProperty*)hit.function->find_property(L"ReturnValue"))->get_struct();
            const auto part = layout != nullptr ? layout->find_property(L"Component") : nullptr;
            const auto handle = layout != nullptr ? layout->find_property(L"HitObjectHandle") : nullptr;
            const auto inside = handle != nullptr ? ((API::FStructProperty*)handle)->get_struct() : nullptr;
            const auto actor = inside != nullptr ? inside->find_property(L"ReferenceObject") : nullptr;
            if(part == nullptr || actor == nullptr) return;
            h_weak_part = result + part->get_offset();
            h_weak_actor = result + handle->get_offset() + actor->get_offset();
            good = h_weak_part + 8 <= (int)sizeof(hit.params) && h_weak_actor + 8 <= (int)sizeof(hit.params);
        }
    };

    // Looked up at the first use. A failed search costs a lot, so there is no second one.
    Engine* engine() {
        static Engine e{};
        static const bool told = [] {
            if(!e.good) API::get()->log_error("[hands] Not all engine functions were found: things are used by looking at them");
            return true;
        }();
        (void)told;
        return e.good ? &e : nullptr;
    }

    double apart(const Vec& a, const Vec& b) { return std::sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y) + (a.z - b.z) * (a.z - b.z)); }

    int32_t index_of(API::UObject* object) { return *(int32_t*)((uint8_t*)object + 0xC); }

    // Where the hand is. Its component may be gone by now: then its place in the list of objects is empty or another's.
    void find_hand(Engine& e, Hand& hand) {
        hand.there = false;
        const auto objects = API::FUObjectArray::get();
        if(hand.controller == nullptr || objects == nullptr || objects->get_object(hand.index) != hand.controller || !hand.controller->is_a(e.scene)) return;
        e.place.clear();
        e.place.run(hand.controller);
        hand.at = e.place.get<Vec>(e.p_result);
        hand.there = hand.at.x != 0.0 || hand.at.y != 0.0 || hand.at.z != 0.0;
    }

    bool stops_use(Engine& e, API::UObject* part) {
        e.response.clear();
        e.response.get<uint8_t>(e.r_channel) = INTERACTIVE;
        e.response.run(part);
        return e.response.get<uint8_t>(e.r_result) == BLOCKS;
    }

    // An object remembered over several updates. It may be gone by then.
    struct Known {
        API::UObject* object{};
        int32_t index{};
        API::UObject* alive() const {
            constexpr uint32_t NOT_NOW = 0x4001B630; // a template, still loading, or being destroyed
            const auto objects = API::FUObjectArray::get();
            return object != nullptr && objects != nullptr && objects->get_object(index) == object && (*(uint32_t*)((uint8_t*)object + 8) & NOT_NOW) == 0 ? object : nullptr;
        }
    };

    // The usable things nearby, and those of their parts that a look would stop at.
    class Things {
    public:
        struct Thing { Known actor; std::vector<Known> parts; };
        const std::vector<Thing>& nearby() const { return m_nearby; }
        void forget() { m_nearby.clear(); m_next.clear(); m_at = 0; }

        void go_on(Engine& e, API::UObject* pawn) {
            const auto objects = API::FUObjectArray::get();
            if(objects == nullptr) return;
            const auto count = objects->get_object_count();
            for(const auto end = (std::min)(count, m_at + A_PIECE); m_at < end; ++m_at) {
                const auto object = objects->get_object(m_at);
                if(object == nullptr) continue;
                const auto kind = object->get_class();
                if(kind == nullptr) continue;
                // A class may go and another take its place: asked again after each whole round.
                const auto [it, fresh] = m_kinds.try_emplace(kind, false);
                if(fresh) it->second = object->is_a(e.interaction);
                if(it->second) look_at(e, pawn, {object, m_at});
            }
            if(m_at < count) return;
            m_nearby.swap(m_next);
            m_next.clear();
            m_kinds.clear();
            m_at = 0;
        }

    private:
        void look_at(Engine& e, API::UObject* pawn, const Known& use) {
            if(use.alive() == nullptr) return;
            e.owner.clear();
            e.owner.run(use.object);
            const auto actor = e.owner.get<API::UObject*>(e.w_result);
            if(actor == nullptr || actor == pawn) return;
            Thing thing{{actor, index_of(actor)}, {}};
            if(thing.actor.alive() == nullptr) return;
            e.stands.clear();
            e.stands.run(actor);
            const auto at = e.stands.get<Vec>(e.s_result);
            if(!std::any_of(std::begin(g_hands), std::end(g_hands), [&](const Hand& h) { return h.there && apart(h.at, at) < NEARBY_CM; })) return;
            e.parts.clear();
            e.parts.get<API::UObject*>(e.l_class) = e.primitive;
            e.parts.run(actor);
            API::TArray<API::UObject*> parts{};
            std::memcpy((void*)&parts, e.parts.params + e.l_result, sizeof(parts));
            for(const auto part : parts) if(part != nullptr && stops_use(e, part)) thing.parts.push_back({part, index_of(part)});
            if(!thing.parts.empty()) m_next.push_back(std::move(thing));
        }

        std::vector<Thing> m_nearby, m_next;
        std::unordered_map<void*, bool> m_kinds;
        int32_t m_at{};
    } g_things;

    double g_search_ms{-1.0}; // The slowest of the last round; below 0: none was made.
    uint64_t g_slow_until{};

    double milliseconds() {
        LARGE_INTEGER now{}, rate{};
        QueryPerformanceCounter(&now);
        QueryPerformanceFrequency(&rate);
        return (double)now.QuadPart * 1000.0 / (double)rate.QuadPart;
    }

    // The best thing within reach of one hand. `now`: what is touched already.
    Found search(Engine& e, API::UObject* pawn, int hand, const Found& now) {
        static uint8_t s_types[24]{};
        for(uint8_t i = 0; i < sizeof(s_types); ++i) s_types[i] = i; // Every kind of object.
        struct List { const void* data; int32_t count, room; };
        API::UObject* ignored[1]{pawn};
        const List types{s_types, sizeof(s_types), sizeof(s_types)}, ignore{ignored, 1, 1};
        const auto at = g_hands[hand].at;
        const bool slow = GetTickCount64() < g_slow_until || (g_slow_until != 0 && g_search_ms > SLOW_MS); // Tried once more and still slow: not for both hands.

        std::vector<API::UObject*> near_parts;
        if(slow) {
            for(const auto& thing : g_things.nearby()) {
                if(thing.actor.alive() == nullptr) continue;
                for(const auto& part : thing.parts) if(part.alive() != nullptr) near_parts.push_back(part.object);
            }
        } else {
            e.overlap.clear();
            e.overlap.get<API::UObject*>(e.o_world) = pawn;
            e.overlap.get<Vec>(e.o_at) = at;
            e.overlap.get<float>(e.o_radius) = (float)g_reach;
            std::memcpy(e.overlap.params + e.o_types, &types, sizeof(types)); // Only read; both stay ours.
            std::memcpy(e.overlap.params + e.o_ignore, &ignore, sizeof(ignore));
            e.overlap.get<API::UObject*>(e.o_class) = e.primitive;
            const auto from = milliseconds();
            e.overlap.run();
            g_search_ms = (std::max)(g_search_ms, milliseconds() - from);
            API::TArray<API::UObject*> parts{}; // Ours now: it frees the engine's array.
            std::memcpy((void*)&parts, e.overlap.params + e.o_out, sizeof(parts));
            for(const auto part : parts) if(part != nullptr) near_parts.push_back(part);
        }

        Found best{};
        API::UObject* best_part = nullptr;
        for(const auto part : near_parts) {
            if(!slow && !stops_use(e, part)) continue;

            e.place.clear();
            e.place.run(part);
            const auto middle = apart(e.place.get<Vec>(e.p_result), at);
            if(slow && middle > PART_CM) continue;

            e.owner.clear();
            e.owner.run(part);
            const auto actor = e.owner.get<API::UObject*>(e.w_result);
            if(actor == nullptr || actor == pawn) continue;

            e.closest.clear();
            e.closest.get<Vec>(e.c_point) = at;
            e.closest.run(part);
            const auto away = (double)e.closest.get<float>(e.c_result);
            // The engine's search only finds what is in reach. Below 0: the part can not tell, its middle has to do.
            if(slow && (away >= 0.0 ? away : middle) > g_reach) continue;
            // Inside several at once: the one whose middle is nearest.
            auto score = (away >= 0.0 ? (std::min)(away, g_reach) : g_reach) + 0.02 * (std::min)(middle, 500.0);

            e.component.clear();
            e.component.get<API::UObject*>(e.g_class) = e.interaction;
            e.component.run(actor);
            const auto use = e.component.get<API::UObject*>(e.g_result);
            const auto item = actor->is_a(e.item);
            if(use == nullptr) {
                score += 50.0;
            } else if(!use->get_bool_property(L"bIsInteractionActive")) {
                if(item) continue; // Taken already.
                score += 100.0;
            }
            if(actor == now.actor && hand == now.hand && index_of(actor) == now.what.index) score -= STAY_CM;
            if(score < best.score) {
                best.actor = actor; best.score = score; best.item = item; best.hand = hand;
                best_part = part;
            }
        }
        if(best.actor == nullptr) return best;

        e.hit.clear();
        e.hit.get<API::UObject*>(e.h_actor) = best.actor;
        e.hit.get<API::UObject*>(e.h_part) = best_part;
        e.hit.get<int32_t>(e.h_item) = -1;
        e.hit.run();
        best.what = e.hit.get<Weak>(e.h_weak_actor);
        best.part = e.hit.get<Weak>(e.h_weak_part);
        if(!best.what || !best.part || best.what.index != index_of(best.actor) || best.part.index != index_of(best_part)) return {};
        return best;
    }

    void tell(const std::string& what) {
        if(what == g_told) return;
        g_told = what;
        API::get()->dispatch_lua_event("Stalker2.HandTarget", what);
    }

    void on_update(void* self) {
        const auto now = GetTickCount64();
        const auto pawn = API::get()->get_local_pawn(0);
        g_updated_at = now;
        const auto e = now - g_hands_at < FORGET_MS && pawn != nullptr ? engine() : nullptr;
        if(e == nullptr) {
            g_found = {};
            g_original(self);
            tell("none");
            return;
        }

        if(now - g_searched_at >= SEARCH_MS) {
            g_searched_at = now;
            // Twice in a row, so that one hiccup does not count.
            static int slow_ones{};
            if(now >= g_slow_until && g_search_ms >= 0.0) {
                slow_ones = g_search_ms > SLOW_MS ? slow_ones + 1 : 0;
                if(slow_ones >= 2) {
                    if(g_slow_until == 0 || now - g_slow_until > SLOW_FOR_MS) API::get()->log_info("[hands] The engine needs %.1f ms for a search around a hand here: things nearby are listed instead", g_search_ms);
                    g_slow_until = now + SLOW_FOR_MS;
                    slow_ones = 1; // The next slow one decides.
                } else if(slow_ones == 0 && g_slow_until != 0) {
                    API::get()->log_info("[hands] The engine's search is fast again");
                    g_slow_until = 0;
                    g_things.forget();
                }
            }
            g_search_ms = -1.0;
            Found best{};
            for(int hand = 0; hand < 2; ++hand) {
                find_hand(*e, g_hands[hand]);
                if(!g_hands[hand].there) continue;
                const auto found = search(*e, pawn, hand, g_found);
                if(found.score < best.score) best = found;
            }
            g_found = best;
        }

        if(now < g_slow_until) g_things.go_on(*e, pawn);

        const auto me = (uint8_t*)self;
        const auto deaf = [me] { // What the eyes see is not listened to.
            *(uint64_t*)(me + EYE_TRACE) = 0;
            *(uint64_t*)(me + BACK_TRACE) = 0;
        };
        const auto touched = g_found.hand >= 0;
        if(touched) {
            deaf();
            *(Weak*)(me + CANDIDATE) = g_found.what;
            *(Weak*)(me + CANDIDATE + sizeof(Weak)) = g_found.part;
            if(me[CANDIDATE_SET] == 0) {
                std::memset(me + CANDIDATE_ARRAY, 0, 16);
                me[CANDIDATE_SET] = 1;
            }
            me[LOST] = 0;
        } else if(!g_eyes) {
            deaf();
            if(*(Weak*)(me + TARGET)) me[LOST] = 1;
        }
        g_original(self);
        if(touched || !g_eyes) deaf();

        // Only what the game itself has taken counts.
        if(touched && *(Weak*)(me + TARGET) == g_found.what) tell(std::string{g_found.hand == 0 ? "left" : "right"} + (g_found.item ? " item" : " thing"));
        else tell("none");
    }
}

// "reach eyes left right": centimetres; whether looking still counts; each hand's motion controller component, 0: it takes no part.
void on_hands(const char* data) {
    int eyes = 1;
    double reach = 0;
    unsigned long long hands[2]{};
    if(std::sscanf(data, "%lf %d %llu %llu", &reach, &eyes, &hands[0], &hands[1]) != 4 || !(reach > 0.0 && reach <= 100.0)) {
        g_hands_at = 0;
        return;
    }
    g_reach = reach;
    g_eyes = eyes != 0;
    for(int i = 0; i < 2; ++i) {
        const auto controller = (API::UObject*)hands[i]; // Alive: the script holds it now.
        g_hands[i] = {controller, controller != nullptr ? index_of(controller) : 0};
    }
    g_hands_at = GetTickCount64();
}

// The game does not update it in talks and menus.
void on_tick() {
    if(g_told != "none" && GetTickCount64() - g_updated_at > STALE_MS) { g_found = {}; tell("none"); }
}

void hook() {
    const auto exe = utility::get_executable();
    const auto fn = utility::scan(exe, "41 57 41 56 41 55 41 54 56 57 55 53 B8 F8 17 00 00 E8 ? ? ? ? 48 29 C4 66 44 0F 29 BC 24 E0 17 00 00 66 44 0F 29 B4 24 D0 17 00 00");
    const auto entry = fn ? utility::find_function_entry(*fn) : nullptr;
    const auto size = entry != nullptr ? entry->EndAddress - entry->BeginAddress : 0;
    // cmp [rsi+190h], 0 ... cmp [rsi+188h], 0; lea rbx, [rsi+168h]; lea rcx, [rsi+0B0h]; mov [rsi+0F8h], 0: the places above.
    if(size == 0 || !utility::scan(*fn, size, "80 BE 90 01 00 00 00 0F 85 ? ? ? ? 80 BE 88 01 00 00 00") || !utility::scan(*fn, size, "48 8D 9E 68 01 00 00") ||
       !utility::scan(*fn, size, "48 8D 8E B0 00 00 00") || !utility::scan(*fn, size, "48 C7 86 F8 00 00 00 00 00 00 00")) {
        API::get()->log_error("[hands] The interaction function was not found: things are used by looking at them");
        return;
    }
    const auto id = API::get()->param()->functions->register_inline_hook((void*)*fn, (void*)&on_update, (void**)&g_original);
    if(id == -1) API::get()->log_error("[hands] Failed to hook the interaction function");
    else API::get()->log_info("[hands] Hooked the interaction function at exe+0x%llX", (unsigned long long)(*fn - (uintptr_t)exe));
}
}
