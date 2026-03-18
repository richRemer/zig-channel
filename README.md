Zig implementation of something not entirely unlike Go channels.

**Usage**
```zig
const Channel = @import("channel").Channel;

// setup channel
const FooChannel = Channel(Foo);
var scoped: FooChannel = .{};
const ch = &scoped;

// from one thread
ch.send(Foo{});

// from another thread
var foo = ch.receive();
```

### Features and Limitations
 * send does not block unless channel already has value
    * this is different from Go channels, where send blocks until receiver
    * Go channels have delivery receipts
    * these channels may report value sent, even if not received
 * Channel(T).send and Channel(T).receive both block
 * channel holds a single value
 * any number of senders and receivers can use a single channel