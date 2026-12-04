#import "QwenRunner.h"
#import <rnllama/llama.h>
#import <os/proc.h>
#import <mach/mach.h>
#import <TargetConditionals.h>
#include <stdexcept>
#include <atomic>
#include <memory>
#include <vector>
#include <string>
#include <algorithm>

static uint64_t footprint() {
    task_vm_info_data_t info = {};
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    return task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) == KERN_SUCCESS ? info.phys_footprint : 0;
}
static void quietLog(enum lm_ggml_log_level, const char *, void *) {}
static bool abortDecode(void *state) { return ((std::atomic_bool *)state)->load(); }
static bool loadProgress(float, void *state) { return !abortDecode(state); }

@implementation QwenRunner {
    std::atomic_bool _cancelled;
}
- (instancetype)init { if ((self = [super init])) _cancelled = false; return self; }
- (void)cancel { _cancelled = true; }
+ (uint64_t)availableMemory { return os_proc_available_memory(); }
- (void)generateWithPath:(NSString *)path text:(NSString *)text template:(NSString *)templateName memoryFloor:(uint64_t)memoryFloor contextTokens:(int)contextTokens completion:(void (^)(NSString *, NSError *))completion {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("com.windowmoew.qwen", DISPATCH_QUEUE_SERIAL);
        llama_log_set(quietLog, nullptr);
        llama_backend_init();
    });
    dispatch_async(queue, ^{
        @autoreleasepool {
            NSError *error = nil;
            NSString *result = nil;
            uint64_t peak = footprint();
            const size_t available = os_proc_available_memory();
            try {
                if (self->_cancelled) throw std::runtime_error("Cancelled");
                const bool chatml = [templateName isEqualToString:@"chatml"];
                const char *label = chatml ? "SmolLM2" : "Qwen3";
                const int contextLength = contextTokens < 128 ? 128 : contextTokens;
                // A conservative admission check, not a guarantee against OS termination.
                // mmap avoids a full copied weight buffer but vocabulary/compute/KV still cost memory.
                #if !TARGET_OS_SIMULATOR
                if (memoryFloor > 0 && available < memoryFloor) {
                    std::string message = std::string("iOS is not giving this keyboard enough memory for ") + label + ". Typing still works.";
                    throw std::runtime_error(message);
                }
                #endif
                auto mp = llama_model_default_params();
                mp.n_gpu_layers = 0;
                mp.load_mode = LLAMA_LOAD_MODE_MMAP;
                mp.use_extra_bufts = false;
                mp.load_mtp = false;
                mp.progress_callback = loadProgress;
                mp.progress_callback_user_data = &self->_cancelled;
                std::unique_ptr<llama_model, decltype(&llama_model_free)> model(llama_model_load_from_file(path.UTF8String, mp), llama_model_free);
                if (!model) {
                    std::string message = std::string(label) + " could not load. Check the model download or available memory.";
                    throw std::runtime_error(message);
                }
                peak = std::max(peak, footprint());
                auto cp = llama_context_default_params();
                const int batch = contextLength > 256 ? 32 : 16;
                cp.n_ctx = contextLength; cp.n_batch = batch; cp.n_ubatch = batch;
                cp.n_threads = 2; cp.n_threads_batch = 2;
                cp.offload_kqv = false; cp.op_offload = false;
                cp.abort_callback = abortDecode; cp.abort_callback_data = &self->_cancelled;
                std::unique_ptr<llama_context, decltype(&llama_free)> context(llama_init_from_model(model.get(), cp), llama_free);
                if (!context) {
                    std::string message = std::string(label) + " could not allocate its context.";
                    throw std::runtime_error(message);
                }
                const llama_vocab *vocab = llama_model_get_vocab(model.get());
                // Never log host text. Qwen3 needs its non-thinking suffix; SmolLM2 is plain ChatML.
                std::string prompt = chatml
                    ? "<|im_start|>system\nYou are Moew, a kind cat. Reply in the user's language in one short sentence.<|im_end|>\n<|im_start|>user\n"
                    : "<|im_start|>system\nYou are Moew, a kind cat. Reply in the user's language in one short sentence. /no_think<|im_end|>\n<|im_start|>user\n";
                prompt += text.UTF8String;
                prompt += chatml
                    ? "<|im_end|>\n<|im_start|>assistant\n"
                    : "<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n";
                std::vector<llama_token> tokens(prompt.size() + 16);
                int count = llama_tokenize(vocab, prompt.data(), (int)prompt.size(), tokens.data(), (int)tokens.size(), false, true);
                const int maxInput = contextLength > 256 ? 384 : 160;
                if (count < 1 || count > maxInput) throw std::runtime_error("Please use a shorter question (under about 300 characters).");
                tokens.resize(count);
                for (int i = 0; i < count; i += batch) {
                    if (self->_cancelled) throw std::runtime_error("Cancelled");
                    if (llama_decode(context.get(), llama_batch_get_one(tokens.data() + i, std::min(batch, count - i))))
                        throw std::runtime_error("Generation stopped. Try a shorter question.");
                    peak = std::max(peak, footprint());
                }
                auto sp = llama_sampler_chain_default_params();
                std::unique_ptr<llama_sampler, decltype(&llama_sampler_free)> sampler(llama_sampler_chain_init(sp), llama_sampler_free);
                llama_sampler_chain_add(sampler.get(), llama_sampler_init_top_k(20));
                llama_sampler_chain_add(sampler.get(), llama_sampler_init_top_p(0.8, 1));
                llama_sampler_chain_add(sampler.get(), llama_sampler_init_temp(0.7));
                llama_sampler_chain_add(sampler.get(), llama_sampler_init_dist(42));
                std::string output;
                for (int i = 0; i < 80; ++i) {
                    if (self->_cancelled) throw std::runtime_error("Cancelled");
                    auto token = llama_sampler_sample(sampler.get(), context.get(), -1);
                    if (llama_vocab_is_eog(vocab, token)) break;
                    char piece[256];
                    int n = llama_token_to_piece(vocab, token, piece, sizeof(piece), 0, false);
                    if (n > 0) output.append(piece, n);
                    else if (n < 0) {
                        std::vector<char> large(-n);
                        int actual = llama_token_to_piece(vocab, token, large.data(), (int)large.size(), 0, false);
                        if (actual > 0) output.append(large.data(), actual);
                    }
                    if (llama_decode(context.get(), llama_batch_get_one(&token, 1)))
                        throw std::runtime_error("Generation stopped. Try again.");
                    peak = std::max(peak, footprint());
                }
                result = [[NSString alloc] initWithBytes:output.data() length:output.size() encoding:NSUTF8StringEncoding];
                if (!result.length) throw std::runtime_error("The model returned no readable reply. Try again.");
            } catch (const std::exception &e) {
                error = [NSError errorWithDomain:@"MoewQwen" code:1 userInfo:@{NSLocalizedDescriptionKey: @(e.what())}];
            } catch (...) {
                error = [NSError errorWithDomain:@"MoewQwen" code:2 userInfo:@{NSLocalizedDescriptionKey: @"Qwen could not finish this request."}];
            }
            // Diagnostic numbers only. No prompt, generated text, or host-app identifiers.
            NSLog(@"MOEW_QWEN_MEMORY peak_sampled_MB=%.1f available_before_MB=%.1f after_release_MB=%.1f", peak / 1048576.0, available / 1048576.0, footprint() / 1048576.0);
            completion(result, error);
        }
    });
}
@end
